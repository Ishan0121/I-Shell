#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <turbojpeg.h>
#include <unistd.h>
#include <wayland-client.h>

#include "proto/ext-foreign-toplevel-list-v1-client-protocol.h"
#include "proto/ext-image-capture-source-v1-client-protocol.h"
#include "proto/ext-image-copy-capture-v1-client-protocol.h"

struct toplevel_item {
    struct ext_foreign_toplevel_handle_v1 *handle;
    char *identifier;
    char *title;
    char *app_id;
    int done;
    int closed;
    struct toplevel_item *next;
};

struct capture_state {
    struct wl_display *display;
    struct wl_shm *shm;
    struct ext_foreign_toplevel_list_v1 *toplevel_list;
    struct ext_foreign_toplevel_image_capture_source_manager_v1 *source_mgr;
    struct ext_image_copy_capture_manager_v1 *capture_mgr;
    struct toplevel_item *toplevels;
    int list_finished;
};

struct session_state {
    struct wl_shm *shm;
    uint32_t width;
    uint32_t height;
    int has_size;
    uint32_t shm_format;
    int has_format;
    int configured;
    int stopped;
    int frame_done;
    int frame_failed;
};

static int is_supported_format(uint32_t fmt) {
    return fmt == WL_SHM_FORMAT_ARGB8888 ||
           fmt == WL_SHM_FORMAT_XRGB8888 ||
           fmt == WL_SHM_FORMAT_ABGR8888 ||
           fmt == WL_SHM_FORMAT_XBGR8888;
}

static int format_rank(uint32_t fmt) {
    switch (fmt) {
    case WL_SHM_FORMAT_XRGB8888: return 4;
    case WL_SHM_FORMAT_ARGB8888: return 3;
    case WL_SHM_FORMAT_XBGR8888: return 2;
    case WL_SHM_FORMAT_ABGR8888: return 1;
    default: return 0;
    }
}

static int create_shm_file(size_t size) {
    int fd = memfd_create("i-shell-capture", MFD_CLOEXEC);
    if (fd < 0)
        return -1;
    if (ftruncate(fd, (off_t)size) < 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static void mkdir_p(const char *dir) {
    char tmp[1024];
    snprintf(tmp, sizeof(tmp), "%s", dir);
    size_t len = strlen(tmp);
    if (len > 0 && tmp[len - 1] == '/')
        tmp[len - 1] = '\0';
    for (char *p = tmp + 1; *p; p++) {
        if (*p == '/') {
            *p = '\0';
            mkdir(tmp, 0755);
            *p = '/';
        }
    }
    mkdir(tmp, 0755);
}

static void sanitize_id(const char *src, char *dst, size_t dst_sz) {
    size_t j = 0;
    for (size_t i = 0; src[i] && j + 1 < dst_sz; i++) {
        char c = src[i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
            (c >= '0' && c <= '9') || c == '_' || c == '-') {
            dst[j++] = c;
        }
    }
    dst[j] = '\0';
}

static void print_json_str(const char *s) {
    putchar('"');
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        if (c == '"' || c == '\\') {
            putchar('\\');
            putchar(c);
        } else if (c < 0x20) {
            printf("\\u%04x", c);
        } else {
            putchar(c);
        }
    }
    putchar('"');
}

/* Toplevel handle listeners */
static void handle_closed(void *data, struct ext_foreign_toplevel_handle_v1 *h) {
    (void)h;
    struct toplevel_item *item = data;
    item->closed = 1;
}

static void handle_done(void *data, struct ext_foreign_toplevel_handle_v1 *h) {
    (void)h;
    struct toplevel_item *item = data;
    item->done = 1;
}

static void handle_title(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *title) {
    (void)h;
    struct toplevel_item *item = data;
    free(item->title);
    item->title = strdup(title ? title : "");
}

static void handle_app_id(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *app_id) {
    (void)h;
    struct toplevel_item *item = data;
    free(item->app_id);
    item->app_id = strdup(app_id ? app_id : "");
}

static void handle_identifier(void *data, struct ext_foreign_toplevel_handle_v1 *h, const char *id) {
    (void)h;
    struct toplevel_item *item = data;
    free(item->identifier);
    item->identifier = strdup(id ? id : "");
}

static const struct ext_foreign_toplevel_handle_v1_listener toplevel_handle_listener = {
    .closed = handle_closed,
    .done = handle_done,
    .title = handle_title,
    .app_id = handle_app_id,
    .identifier = handle_identifier,
};

/* Toplevel list listeners */
static void list_toplevel(void *data, struct ext_foreign_toplevel_list_v1 *list,
                          struct ext_foreign_toplevel_handle_v1 *handle) {
    (void)list;
    struct capture_state *st = data;
    struct toplevel_item *item = calloc(1, sizeof(*item));
    item->handle = handle;
    item->next = st->toplevels;
    st->toplevels = item;
    ext_foreign_toplevel_handle_v1_add_listener(handle, &toplevel_handle_listener, item);
}

static void list_finished(void *data, struct ext_foreign_toplevel_list_v1 *list) {
    (void)list;
    struct capture_state *st = data;
    st->list_finished = 1;
}

static const struct ext_foreign_toplevel_list_v1_listener toplevel_list_listener = {
    .toplevel = list_toplevel,
    .finished = list_finished,
};

/* Registry listeners */
static void registry_global(void *data, struct wl_registry *reg, uint32_t name,
                            const char *iface, uint32_t ver) {
    (void)ver;
    struct capture_state *st = data;
    if (strcmp(iface, wl_shm_interface.name) == 0) {
        st->shm = wl_registry_bind(reg, name, &wl_shm_interface, 1);
    } else if (strcmp(iface, ext_foreign_toplevel_list_v1_interface.name) == 0) {
        st->toplevel_list = wl_registry_bind(reg, name, &ext_foreign_toplevel_list_v1_interface, 1);
        ext_foreign_toplevel_list_v1_add_listener(st->toplevel_list, &toplevel_list_listener, st);
    } else if (strcmp(iface, ext_foreign_toplevel_image_capture_source_manager_v1_interface.name) == 0) {
        st->source_mgr = wl_registry_bind(reg, name, &ext_foreign_toplevel_image_capture_source_manager_v1_interface, 1);
    } else if (strcmp(iface, ext_image_copy_capture_manager_v1_interface.name) == 0) {
        st->capture_mgr = wl_registry_bind(reg, name, &ext_image_copy_capture_manager_v1_interface, 1);
    }
}

static void registry_remove(void *data, struct wl_registry *reg, uint32_t name) {
    (void)data; (void)reg; (void)name;
}

static const struct wl_registry_listener registry_listener = {
    .global = registry_global,
    .global_remove = registry_remove,
};

/* Session listeners */
static void session_buffer_size(void *data, struct ext_image_copy_capture_session_v1 *s,
                                uint32_t w, uint32_t h) {
    (void)s;
    struct session_state *ss = data;
    ss->width = w;
    ss->height = h;
    ss->has_size = 1;
}

static void session_shm_format(void *data, struct ext_image_copy_capture_session_v1 *s,
                               uint32_t fmt) {
    (void)s;
    struct session_state *ss = data;
    if (is_supported_format(fmt) && (!ss->has_format || format_rank(fmt) > format_rank(ss->shm_format))) {
        ss->shm_format = fmt;
        ss->has_format = 1;
    }
}

static void session_dmabuf_device(void *data, struct ext_image_copy_capture_session_v1 *s,
                                  struct wl_array *dev) {
    (void)data; (void)s; (void)dev;
}

static void session_dmabuf_format(void *data, struct ext_image_copy_capture_session_v1 *s,
                                  uint32_t fmt, struct wl_array *mods) {
    (void)data; (void)s; (void)fmt; (void)mods;
}

static void session_done(void *data, struct ext_image_copy_capture_session_v1 *s) {
    (void)s;
    struct session_state *ss = data;
    ss->configured = 1;
}

static void session_stopped(void *data, struct ext_image_copy_capture_session_v1 *s) {
    (void)s;
    struct session_state *ss = data;
    ss->stopped = 1;
}

static const struct ext_image_copy_capture_session_v1_listener session_listener = {
    .buffer_size = session_buffer_size,
    .shm_format = session_shm_format,
    .dmabuf_device = session_dmabuf_device,
    .dmabuf_format = session_dmabuf_format,
    .done = session_done,
    .stopped = session_stopped,
};

/* Frame listeners */
static void frame_transform(void *data, struct ext_image_copy_capture_frame_v1 *f, uint32_t tr) {
    (void)data; (void)f; (void)tr;
}
static void frame_damage(void *data, struct ext_image_copy_capture_frame_v1 *f,
                         int32_t x, int32_t y, int32_t w, int32_t h) {
    (void)data; (void)f; (void)x; (void)y; (void)w; (void)h;
}
static void frame_presentation_time(void *data, struct ext_image_copy_capture_frame_v1 *f,
                                    uint32_t sec_hi, uint32_t sec_lo, uint32_t nsec) {
    (void)data; (void)f; (void)sec_hi; (void)sec_lo; (void)nsec;
}
static void frame_ready(void *data, struct ext_image_copy_capture_frame_v1 *f) {
    (void)f;
    struct session_state *ss = data;
    ss->frame_done = 1;
}
static void frame_failed(void *data, struct ext_image_copy_capture_frame_v1 *f, uint32_t reason) {
    (void)f; (void)reason;
    struct session_state *ss = data;
    ss->frame_failed = 1;
}

static const struct ext_image_copy_capture_frame_v1_listener frame_listener = {
    .transform = frame_transform,
    .damage = frame_damage,
    .presentation_time = frame_presentation_time,
    .ready = frame_ready,
    .failed = frame_failed,
};

static int write_scaled_jpeg(const uint8_t *src, uint32_t sw, uint32_t sh, uint32_t fmt,
                             uint32_t max_w, int quality, const char *out_path) {
    uint32_t dw = sw;
    uint32_t dh = sh;
    if (max_w > 0 && sw > max_w) {
        dw = max_w;
        dh = (uint32_t)(((uint64_t)sh * dw + sw / 2) / sw);
        if (dh < 1) dh = 1;
    }

    uint8_t *dst = malloc((size_t)dw * dh * 4);
    if (!dst)
        return -1;

    if (dw == sw && dh == sh) {
        memcpy(dst, src, (size_t)dw * dh * 4);
    } else {
        /* Bilinear / area-averaged downscale for crisp, alias-free text & UI */
        for (uint32_t y = 0; y < dh; y++) {
            double fy0 = (double)y * sh / dh;
            double fy1 = (double)(y + 1) * sh / dh;
            uint32_t sy0 = (uint32_t)fy0;
            uint32_t sy1 = (uint32_t)fy1;
            if (sy1 <= sy0) sy1 = sy0 + 1;
            if (sy1 > sh) sy1 = sh;

            for (uint32_t x = 0; x < dw; x++) {
                double fx0 = (double)x * sw / dw;
                double fx1 = (double)(x + 1) * sw / dw;
                uint32_t sx0 = (uint32_t)fx0;
                uint32_t sx1 = (uint32_t)fx1;
                if (sx1 <= sx0) sx1 = sx0 + 1;
                if (sx1 > sw) sx1 = sw;

                uint32_t r = 0, g = 0, b = 0, cnt = 0;
                for (uint32_t sy = sy0; sy < sy1; sy++) {
                    const uint8_t *row = src + (size_t)sy * sw * 4;
                    for (uint32_t sx = sx0; sx < sx1; sx++) {
                        const uint8_t *px = row + (size_t)sx * 4;
                        b += px[0];
                        g += px[1];
                        r += px[2];
                        cnt++;
                    }
                }
                uint8_t *dpx = dst + ((size_t)y * dw + x) * 4;
                dpx[0] = (uint8_t)(b / cnt);
                dpx[1] = (uint8_t)(g / cnt);
                dpx[2] = (uint8_t)(r / cnt);
                dpx[3] = 255;
            }
        }
    }

    int tjpf = (fmt == WL_SHM_FORMAT_ABGR8888 || fmt == WL_SHM_FORMAT_XBGR8888) ? TJPF_RGBX : TJPF_BGRX;
    tjhandle tj = tjInitCompress();
    if (!tj) {
        free(dst);
        return -1;
    }

    unsigned char *jpeg_buf = NULL;
    unsigned long jpeg_size = 0;
    int rc = tjCompress2(tj, dst, (int)dw, 0, (int)dh, tjpf, &jpeg_buf, &jpeg_size,
                         TJSAMP_420, quality, TJFLAG_FASTDCT);
    tjDestroy(tj);
    free(dst);
    if (rc != 0 || !jpeg_buf) {
        if (jpeg_buf) tjFree(jpeg_buf);
        return -1;
    }

    char tmp_path[1200];
    snprintf(tmp_path, sizeof(tmp_path), "%s.tmp", out_path);
    FILE *fp = fopen(tmp_path, "wb");
    if (!fp) {
        tjFree(jpeg_buf);
        return -1;
    }
    size_t written = fwrite(jpeg_buf, 1, jpeg_size, fp);
    fclose(fp);
    tjFree(jpeg_buf);

    if (written != jpeg_size) {
        unlink(tmp_path);
        return -1;
    }
    if (rename(tmp_path, out_path) != 0) {
        unlink(tmp_path);
        return -1;
    }
    return 0;
}

static int capture_one(struct capture_state *st, struct toplevel_item *item,
                       const char *out_dir, uint32_t max_w, int quality) {
    if (!item->identifier || !item->identifier[0] || item->closed)
        return -1;

    struct ext_image_capture_source_v1 *src =
        ext_foreign_toplevel_image_capture_source_manager_v1_create_source(st->source_mgr, item->handle);
    if (!src)
        return -1;

    struct session_state ss = {0};
    ss.shm = st->shm;
    struct ext_image_copy_capture_session_v1 *sess =
        ext_image_copy_capture_manager_v1_create_session(st->capture_mgr, src, 0);
    ext_image_copy_capture_session_v1_add_listener(sess, &session_listener, &ss);

    while (!ss.configured && !ss.stopped) {
        if (wl_display_dispatch(st->display) < 0)
            break;
    }

    int ok = -1;
    if (ss.configured && !ss.stopped && ss.has_size && ss.has_format && ss.width > 0 && ss.height > 0) {
        uint32_t stride = ss.width * 4;
        size_t size = (size_t)stride * ss.height;
        int fd = create_shm_file(size);
        if (fd >= 0) {
            void *map = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
            if (map != MAP_FAILED) {
                struct wl_shm_pool *pool = wl_shm_create_pool(st->shm, fd, (int32_t)size);
                struct wl_buffer *buf = wl_shm_pool_create_buffer(
                    pool, 0, (int32_t)ss.width, (int32_t)ss.height, (int32_t)stride, ss.shm_format);
                wl_shm_pool_destroy(pool);

                struct ext_image_copy_capture_frame_v1 *frame =
                    ext_image_copy_capture_session_v1_create_frame(sess);
                ext_image_copy_capture_frame_v1_add_listener(frame, &frame_listener, &ss);
                ext_image_copy_capture_frame_v1_attach_buffer(frame, buf);
                ext_image_copy_capture_frame_v1_damage_buffer(frame, 0, 0, (int32_t)ss.width, (int32_t)ss.height);
                ext_image_copy_capture_frame_v1_capture(frame);

                while (!ss.frame_done && !ss.frame_failed && !ss.stopped) {
                    if (wl_display_dispatch(st->display) < 0)
                        break;
                }

                if (ss.frame_done) {
                    char safe_id[256];
                    sanitize_id(item->identifier, safe_id, sizeof(safe_id));
                    if (safe_id[0]) {
                        char out_path[1100];
                        snprintf(out_path, sizeof(out_path), "%s/%s.jpg", out_dir, safe_id);
                        if (write_scaled_jpeg((const uint8_t *)map, ss.width, ss.height, ss.shm_format,
                                              max_w, quality, out_path) == 0) {
                            printf("{\"id\":");
                            print_json_str(item->identifier);
                            printf(",\"appId\":");
                            print_json_str(item->app_id ? item->app_id : "");
                            printf(",\"title\":");
                            print_json_str(item->title ? item->title : "");
                            printf(",\"w\":%u,\"h\":%u}\n", ss.width, ss.height);
                            ok = 0;
                        }
                    }
                }

                ext_image_copy_capture_frame_v1_destroy(frame);
                wl_buffer_destroy(buf);
                munmap(map, size);
            }
            close(fd);
        }
    }

    ext_image_copy_capture_session_v1_destroy(sess);
    ext_image_capture_source_v1_destroy(src);
    wl_display_flush(st->display);
    return ok;
}

int main(int argc, char **argv) {
    const char *out_dir = "/tmp/i-shell/thumbs";
    const char *only_id = NULL;
    uint32_t max_w = 720;
    int quality = 88;
    int missing_only = 0;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--out") == 0 && i + 1 < argc) {
            out_dir = argv[++i];
        } else if (strcmp(argv[i], "--id") == 0 && i + 1 < argc) {
            only_id = argv[++i];
        } else if (strcmp(argv[i], "--max-width") == 0 && i + 1 < argc) {
            max_w = (uint32_t)atoi(argv[++i]);
        } else if (strcmp(argv[i], "--quality") == 0 && i + 1 < argc) {
            quality = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--missing") == 0) {
            missing_only = 1;
        }
    }

    struct capture_state st = {0};
    st.display = wl_display_connect(NULL);
    if (!st.display) {
        fprintf(stderr, "failed to connect to wayland display\n");
        return 1;
    }

    struct wl_registry *reg = wl_display_get_registry(st.display);
    wl_registry_add_listener(reg, &registry_listener, &st);
    wl_display_roundtrip(st.display);
    wl_display_roundtrip(st.display);

    if (!st.shm || !st.toplevel_list || !st.source_mgr || !st.capture_mgr) {
        fprintf(stderr, "missing ext-image-copy-capture or ext-foreign-toplevel protocols\n");
        return 2;
    }

    mkdir_p(out_dir);

    for (struct toplevel_item *it = st.toplevels; it; it = it->next) {
        if (!it->identifier || it->closed)
            continue;
        if (only_id && strcmp(it->identifier, only_id) != 0)
            continue;
        if (missing_only) {
            char safe_id[256];
            sanitize_id(it->identifier, safe_id, sizeof(safe_id));
            if (safe_id[0]) {
                char out_path[1100];
                snprintf(out_path, sizeof(out_path), "%s/%s.jpg", out_dir, safe_id);
                if (access(out_path, F_OK) == 0) {
                    printf("{\"id\":");
                    print_json_str(it->identifier);
                    printf(",\"appId\":");
                    print_json_str(it->app_id ? it->app_id : "");
                    printf(",\"title\":");
                    print_json_str(it->title ? it->title : "");
                    printf(",\"cached\":true}\n");
                    continue;
                }
            }
        }
        capture_one(&st, it, out_dir, max_w, quality);
    }

    wl_display_disconnect(st.display);
    return 0;
}
