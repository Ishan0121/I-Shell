//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_WAYLAND_DISABLE_WINDOWDECORATION=1
//@ pragma Env QSG_ATLAS_WIDTH=1024
//@ pragma Env QSG_ATLAS_HEIGHT=1024
//@ pragma Env QSG_NO_DEPTH_BUFFER=1
//@ pragma Env QSG_NO_STENCIL_BUFFER=1

import QtQuick
import Quickshell
import "config"
import "services"
import "modules/wall"
import "modules/frame"
import "modules/shell"
import "modules/areapicker"
import "modules/deck"
import "modules/launcher"
import "modules/notifications"
import "modules/osd"
import "modules/polkit"
import "modules/summon"
import "modules/lock"
import "modules/clip"
import "modules/cheatsheet"
import "modules/localsend"
import "modules/hud"
import "modules/overview"
import "modules/session"

ShellRoot {
    StartupReveal {}
    Lock {}
    NotifPopups {}
    ToastOverlay {}
    Osd {}
    VoxtypeOsd {}
    LauncherWindow {}
    ClipWindow {}
    SummonWindow {}
    CheatsheetWindow {}
    LocalSendWindow {}
    OverviewWindow {}
    SessionMenu {}

    // Singletons with side effects (IPC handlers, shortcuts, inhibitor
    // surface, notification daemon, pollers) must be touched once to instantiate.
    Component.onCompleted: [Compositor, Requests, Idle, Vpn, Brightness, ShellState, Audio, Picker, Notifs, Toast, Sound, LockKeys, Voxtype, KeyboardLayout, Weather, FocusTimer, Recorder, Wallhaven, MusicLibrary, LocalSend, NightLight, Launcher, Players, Polkit, Battery, Summon, GameMode, LabScheme, Clipboard]

    Variants {
        model: Quickshell.screens

        Scope {
            id: scope

            required property ShellScreen modelData

            Wall {
                screen: scope.modelData
            }

            EdgeFrame {
                screen: scope.modelData
            }

            ShellSurface {
                screen: scope.modelData
            }

            Loader {
                active: Config.hud.enabled
                sourceComponent: CornerHud { screen: scope.modelData }
            }

            Loader {
                active: Config.edgeRuler.enabled
                sourceComponent: EdgeRuler { screen: scope.modelData }
            }

            Loader {
                active: Config.notch.enabled
                sourceComponent: MicroNotch { screen: scope.modelData }
            }

            Loader {
                active: Config.hairline.enabled
                sourceComponent: HairlineMeter { screen: scope.modelData }
            }

            Deck {
                screen: scope.modelData
            }

            AreaPicker {
                screen: scope.modelData
            }

            PolkitDialog {
                screen: scope.modelData
            }
        }
    }
}
