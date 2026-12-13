' start_hermes.vbs — launch the updater without a console-window flash.
' Works from any directory: resolves its own folder and calls
' update_and_start.ps1 (hidden) that lives next to it.
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh  = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\update_and_start.ps1""", 0, False
