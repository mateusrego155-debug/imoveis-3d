' Abre o Imoveis 3D (sem internet): liga o servidor local escondido e abre o navegador
Set fso = CreateObject("Scripting.FileSystemObject")
pasta = fso.GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & pasta & "\programa\servidor.ps1""", 0, False
