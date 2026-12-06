Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "StrFunc.nsh"
${StrStr}
${UnStrStr}

; Never force-kill the app: its tray Quit restores firmware fan control.
!macro RequireAppClosed PHASE
  ${Do}
    nsExec::ExecToStack 'tasklist /FI "IMAGENAME eq ${APPEXE}" /NH'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not check whether macndowsfan is running. Close it with Quit in its tray menu, then try again." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    !if "${PHASE}" == "install"
      ${StrStr} $2 $1 "${APPEXE}"
    !else
      ${UnStrStr} $2 $1 "${APPEXE}"
    !endif
    ${If} $2 == ""
      ${ExitDo}
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "Quit macndowsfan using its tray menu to restore automatic fan control, then choose Retry." /SD IDCANCEL IDRETRY +3
    SetErrorLevel 1
    Abort
  ${Loop}
!macroend

!define APPNAME "macndowsfan"
!define APPEXE "macndowsfan.exe"
!define APPVERSION "0.3.6"
!define PUBLISHER "macndowsfan"
!define UNINSTKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\macndowsfan"
!define ROOT "${__FILEDIR__}\.."

Var AppleSMCWasRunning
Var AppleSMCStopAttempted
Var AppleSMCOriginalImagePath
Var AppleSMCOriginalStart
Var AppleSMCServiceCreated
Var AppleSMCConfigChanged

Name "${APPNAME}"
OutFile "${__FILEDIR__}\output\macndowsfan-setup-${APPVERSION}.exe"
InstallDir "$PROGRAMFILES64\${APPNAME}"
InstallDirRegKey HKLM "Software\macndowsfan" "InstallDir"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
BrandingText "${APPNAME} ${APPVERSION}"

VIProductVersion "${APPVERSION}.0"
VIAddVersionKey /LANG=1033 "ProductName" "${APPNAME}"
VIAddVersionKey /LANG=1033 "FileDescription" "${APPNAME} installer"
VIAddVersionKey /LANG=1033 "FileVersion" "${APPVERSION}"
VIAddVersionKey /LANG=1033 "ProductVersion" "${APPVERSION}"
VIAddVersionKey /LANG=1033 "CompanyName" "${PUBLISHER}"
VIAddVersionKey /LANG=1033 "LegalCopyright" "MIT"

!define MUI_ABORTWARNING
!define MUI_ICON "${ROOT}\assets\macndowsfan.ico"
!define MUI_UNICON "${ROOT}\assets\macndowsfan.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APPEXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Launch ${APPNAME}"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Function .onInit
  SetRegView 64
FunctionEnd

Function .onInstFailed
  ; Restore the previous service configuration after a failed upgrade where possible.
  ${If} $AppleSMCConfigChanged == 1
    ${If} $AppleSMCServiceCreated == 1
      nsExec::ExecToLog 'sc.exe stop AppleSMC'
      StrCpy $3 0
      ${Do}
        nsExec::ExecToStack 'sc.exe query AppleSMC'
        Pop $0
        Pop $1
        ${StrStr} $2 $1 "STOPPED"
        ${If} $2 != ""
          nsExec::ExecToLog 'sc.exe delete AppleSMC'
          ${ExitDo}
        ${EndIf}
        IntOp $3 $3 + 1
        ${If} $3 >= 20
          ${ExitDo}
        ${EndIf}
        Sleep 500
      ${Loop}
    ${Else}
      nsExec::ExecToLog 'sc.exe config AppleSMC binPath= "$AppleSMCOriginalImagePath" start= $AppleSMCOriginalStart'
      ${If} $AppleSMCWasRunning == 1
        nsExec::ExecToLog 'sc.exe start AppleSMC'
      ${EndIf}
    ${EndIf}
  ${EndIf}
FunctionEnd

Section "macndowsfan" SecMain
  SetShellVarContext all
  SetRegView 64

  !insertmacro RequireAppClosed install

  ; Terminate any conflicting third-party fan apps holding the exclusive \\.\APPLESMC lock.
  nsExec::ExecToLog 'taskkill.exe /F /IM MacsFanControl.exe'

  ; Capture service configuration and require a confirmed STOPPED state before extraction.
  StrCpy $AppleSMCWasRunning 0
  StrCpy $AppleSMCStopAttempted 0
  StrCpy $AppleSMCServiceCreated 0
  StrCpy $AppleSMCConfigChanged 0
  ReadRegStr $AppleSMCOriginalImagePath HKLM "SYSTEM\CurrentControlSet\Services\AppleSMC" "ImagePath"
  ReadRegDWORD $AppleSMCOriginalStart HKLM "SYSTEM\CurrentControlSet\Services\AppleSMC" "Start"
  ${If} $AppleSMCOriginalImagePath != ""
    nsExec::ExecToStack 'sc.exe query AppleSMC'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not query the AppleSMC driver service. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    ${StrStr} $2 $1 "STOPPED"
    ${If} $2 == ""
      StrCpy $AppleSMCWasRunning 1
      StrCpy $AppleSMCStopAttempted 1
      nsExec::ExecToLog 'sc.exe stop AppleSMC'
    ${EndIf}
    StrCpy $3 0
    ${Do}
      nsExec::ExecToStack 'sc.exe query AppleSMC'
      Pop $0
      Pop $1
      ${If} $0 != 0
        MessageBox MB_OK|MB_ICONSTOP "Could not query the AppleSMC driver service while stopping it. The installation was aborted." /SD IDOK
        SetErrorLevel 1
        Abort
      ${EndIf}
      ${StrStr} $2 $1 "STOPPED"
      ${If} $2 != ""
        ${ExitDo}
      ${EndIf}
      IntOp $3 $3 + 1
      ${If} $3 >= 20
        MessageBox MB_OK|MB_ICONSTOP "The AppleSMC driver service did not stop. The installation was aborted so its driver remains unchanged." /SD IDOK
        SetErrorLevel 1
        Abort
      ${EndIf}
      Sleep 500
    ${Loop}
  ${EndIf}

  ; Clean registry entries written by older 32-bit installer builds.
  SetRegView 32
  DeleteRegKey HKLM "${UNINSTKEY}"
  DeleteRegKey HKLM "Software\macndowsfan"
  SetRegView 64

  SetOutPath "$INSTDIR"
  File /r /x "macndowsfan-setup-*.exe" "${ROOT}\dist\*.*"
  WriteUninstaller "$INSTDIR\uninstall.exe"

  CreateDirectory "$SMPROGRAMS\${APPNAME}"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\${APPEXE}"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\Uninstall ${APPNAME}.lnk" "$INSTDIR\uninstall.exe"
  CreateShortcut "$DESKTOP\${APPNAME}.lnk" "$INSTDIR\${APPEXE}"

  WriteRegStr HKLM "Software\macndowsfan" "InstallDir" "$INSTDIR"
  WriteRegStr HKLM "${UNINSTKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKLM "${UNINSTKEY}" "DisplayVersion" "${APPVERSION}"
  WriteRegStr HKLM "${UNINSTKEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKLM "${UNINSTKEY}" "DisplayIcon" "$INSTDIR\${APPEXE}"
  WriteRegStr HKLM "${UNINSTKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UNINSTKEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKLM "${UNINSTKEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKLM "${UNINSTKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNINSTKEY}" "NoRepair" 1

  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "${APPNAME}" '"$INSTDIR\${APPEXE}" --startup'

  ReadRegDWORD $0 HKLM "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" "Installed"
  ${If} $0 != 1
    DetailPrint "Installing Microsoft Visual C++ 2015-2022 Redistributable (x64)..."
    InitPluginsDir
    File /oname=$PLUGINSDIR\VC_redist.x64.exe "${ROOT}\installer\redist\VC_redist.x64.exe"
    nsExec::ExecToLog '"$PLUGINSDIR\VC_redist.x64.exe" /install /quiet /norestart'
    Delete "$PLUGINSDIR\VC_redist.x64.exe"
  ${EndIf}

  ; The build script verifies this bundled driver before NSIS is invoked.
  ${IfNot} ${FileExists} "$INSTDIR\applesmc.sys"
    MessageBox MB_ICONSTOP|MB_OK "The AppleSMC driver was not found. The installation was aborted." /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}

  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "Macs Fan Control"
  DeleteRegValue HKLM "Software\Microsoft\Windows\CurrentVersion\Run" "Macs Fan Control"
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "MacsFanControl"
  DeleteRegValue HKLM "Software\Microsoft\Windows\CurrentVersion\Run" "MacsFanControl"

  ; Configure and validate the AppleSMC service before starting it.
  ReadRegStr $0 HKLM "SYSTEM\CurrentControlSet\Services\AppleSMC" "ImagePath"
  ${If} $0 != ""
    StrCpy $AppleSMCConfigChanged 1
    nsExec::ExecToStack 'sc.exe config AppleSMC binPath= "\??\$INSTDIR\applesmc.sys"'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not configure the AppleSMC driver service. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    nsExec::ExecToStack 'sc.exe config AppleSMC start= auto'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not configure AppleSMC to start automatically. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
  ${Else}
    nsExec::ExecToStack 'sc.exe create AppleSMC type= kernel start= auto error= normal binPath= "\??\$INSTDIR\applesmc.sys" DisplayName= "Apple SMC service"'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not create the AppleSMC driver service. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    StrCpy $AppleSMCServiceCreated 1
    StrCpy $AppleSMCConfigChanged 1
  ${EndIf}

  nsExec::ExecToStack 'sc.exe qc AppleSMC'
  Pop $0
  Pop $1
  ${If} $0 != 0
    MessageBox MB_OK|MB_ICONSTOP "Could not query the AppleSMC driver service configuration. The installation was aborted." /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}
  ${StrStr} $2 $1 "AUTO_START"
  ${If} $2 == ""
    MessageBox MB_OK|MB_ICONSTOP "AppleSMC was not configured for automatic start. The installation was aborted." /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}

  ReadRegStr $0 HKLM "SYSTEM\CurrentControlSet\Services\AppleSMC" "ImagePath"
  ${StrStr} $2 $0 "$INSTDIR\applesmc.sys"
  ${If} $2 == ""
    MessageBox MB_OK|MB_ICONSTOP "AppleSMC was not configured to use the installed driver. The installation was aborted." /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}

  nsExec::ExecToStack 'sc.exe start AppleSMC'
  Pop $0
  Pop $1
  ${If} $0 != 0
    MessageBox MB_OK|MB_ICONSTOP "Could not start the AppleSMC driver service. The installation was aborted." /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}
  StrCpy $3 0
  ${Do}
    nsExec::ExecToStack 'sc.exe query AppleSMC'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not query AppleSMC after starting it. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    ${StrStr} $2 $1 "RUNNING"
    ${If} $2 != ""
      ${ExitDo}
    ${EndIf}
    ${StrStr} $2 $1 "STOPPED"
    ${If} $2 != ""
      MessageBox MB_OK|MB_ICONSTOP "AppleSMC stopped unexpectedly after it was started. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    IntOp $3 $3 + 1
    ${If} $3 >= 20
      MessageBox MB_OK|MB_ICONSTOP "AppleSMC did not reach the RUNNING state. The installation was aborted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    Sleep 500
  ${Loop}
SectionEnd

Section "Uninstall"
  SetShellVarContext all

  !insertmacro RequireAppClosed uninstall

  SetRegView 32
  DeleteRegKey HKLM "${UNINSTKEY}"
  DeleteRegKey HKLM "Software\macndowsfan"
  SetRegView 64

  ; Delete only our service, and only after a confirmed STOPPED state.
  ReadRegStr $0 HKLM "SYSTEM\CurrentControlSet\Services\AppleSMC" "ImagePath"
  ${If} $0 == "\??\$INSTDIR\applesmc.sys"
    nsExec::ExecToStack 'sc.exe query AppleSMC'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not query AppleSMC while uninstalling. The service was not deleted." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    ${UnStrStr} $2 $1 "STOPPED"
    ${If} $2 == ""
      nsExec::ExecToLog 'sc.exe stop AppleSMC'
    ${EndIf}
    StrCpy $3 0
    ${Do}
      nsExec::ExecToStack 'sc.exe query AppleSMC'
      Pop $0
      Pop $1
      ${If} $0 != 0
        MessageBox MB_OK|MB_ICONSTOP "Could not query AppleSMC while uninstalling. The service was not deleted." /SD IDOK
        SetErrorLevel 1
        Abort
      ${EndIf}
      ${UnStrStr} $2 $1 "STOPPED"
      ${If} $2 != ""
        ${ExitDo}
      ${EndIf}
      IntOp $3 $3 + 1
      ${If} $3 >= 20
        MessageBox MB_OK|MB_ICONSTOP "AppleSMC did not stop. The service was not deleted." /SD IDOK
        SetErrorLevel 1
        Abort
      ${EndIf}
      Sleep 500
    ${Loop}
    nsExec::ExecToStack 'sc.exe delete AppleSMC'
    Pop $0
    Pop $1
    ${If} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not delete the AppleSMC driver service." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
  ${EndIf}

  Delete "$DESKTOP\${APPNAME}.lnk"
  Delete "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk"
  Delete "$SMPROGRAMS\${APPNAME}\Uninstall ${APPNAME}.lnk"
  RMDir "$SMPROGRAMS\${APPNAME}"
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "${APPNAME}"
  DeleteRegKey HKLM "${UNINSTKEY}"
  DeleteRegKey HKLM "Software\macndowsfan"

  IfSilent no_settings
  MessageBox MB_YESNO|MB_DEFBUTTON2 "Also remove saved settings and logs?" IDNO no_settings
  RMDir /r "$APPDATA\MacndowsFan"

no_settings:
  RMDir /r "$INSTDIR"
SectionEnd
