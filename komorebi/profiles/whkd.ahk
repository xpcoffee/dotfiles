#Requires AutoHotkey v2.0
#NoTrayIcon

; komorebi-tray insists on running one AutoHotkey "profile" from this folder,
; and seeds it with its own hotkeys if the folder is empty. Hotkeys here live
; in ../whkdrc instead, so this profile deliberately does nothing.
ExitApp()
