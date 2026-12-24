; One dark window from the first page to the last: picture on top, a light button, a thick progress bar with the percent in it.
ManifestDPIAware true
!define MUI_BGCOLOR "0E0F11"
!define MUI_TEXTCOLOR "FFFFFF"

; an open ProCut is asked to close, which saves the project; only if it does not answer it is ended
!macro pcRunning OUT
  nsExec::Exec `"$SYSDIR\cmd.exe" /C tasklist /FI "IMAGENAME eq ProCut.exe" /FO CSV /NH | "$SYSDIR\findstr.exe" /B /I /C:"\"ProCut.exe\""`
  Pop ${OUT}
!macroend
!macro customCheckAppRunning
  !define PCU ${__LINE__}
  pcAgain_${PCU}:
  !insertmacro pcRunning $R0
  StrCmp $R0 0 0 pcFree_${PCU}
  nsExec::Exec `"$SYSDIR\taskkill.exe" /IM ProCut.exe`
  Pop $R0
  StrCpy $R1 0
  pcWait_${PCU}:
    Sleep 500
    !insertmacro pcRunning $R0
    StrCmp $R0 0 0 pcFree_${PCU}
    IntOp $R1 $R1 + 1
    IntCmp $R1 12 0 pcWait_${PCU} 0
  nsExec::Exec `"$SYSDIR\taskkill.exe" /F /T /IM ProCut.exe`
  Pop $R0
  Sleep 1200
  !insertmacro pcRunning $R0
  StrCmp $R0 0 0 pcFree_${PCU}
  MessageBox MB_RETRYCANCEL|MB_ICONINFORMATION "Please close ProCut, then press Retry." /SD IDCANCEL IDRETRY pcAgain_${PCU}
  Quit
  pcFree_${PCU}:
  Sleep 300
  !undef PCU
!macroend

!ifndef BUILD_UNINSTALLER
!include nsDialogs.nsh
!include LogicLib.nsh
!include WinMessages.nsh

Var pcK
Var pcDir
Var pcPage
Var pcHero
Var pcImg
Var pcImg2
Var pcPath
Var pcH1
Var pcH2
Var pcInner

; pixels of the drawing -> pixels of this screen
!macro PX OUT V
  IntOp ${OUT} ${V} * $pcK
  IntOp ${OUT} ${OUT} / 100
!macroend

!macro pcArt S
  File "/oname=$PLUGINSDIR\hero.bmp" "${BUILD_RESOURCES_DIR}\installer\${S}\hero.bmp"
  File "/oname=$PLUGINSDIR\install.bmp" "${BUILD_RESOURCES_DIR}\installer\${S}\install.bmp"
  File "/oname=$PLUGINSDIR\open.bmp" "${BUILD_RESOURCES_DIR}\installer\${S}\open.bmp"
  File "/oname=$PLUGINSDIR\pcbar.exe" "${BUILD_RESOURCES_DIR}\installer\pcbar.exe"
!macroend

!macro pcHide ID
  GetDlgItem $0 $HWNDPARENT ${ID}
  ShowWindow $0 0
  ; and out of the window, because some pages show them again
  System::Call 'user32::SetWindowPos(p r0, p 0, i -3000, i -3000, i 0, i 0, i 0x15)'
!macroend

; creates one control: TYPE X Y W H TEXT, left in $0
!macro PC TYPE X Y W H TEXT
  !insertmacro PX $R1 ${X}
  !insertmacro PX $R2 ${Y}
  !insertmacro PX $R3 ${W}
  !insertmacro PX $R4 ${H}
  ${NSD_Create${TYPE}} $R1 $R2 $R3 $R4 "${TEXT}"
  Pop $0
!macroend

!macro customWelcomePage
  !define MUI_CUSTOMFUNCTION_GUIINIT pcGui
  Page custom pcWelcome
!macroend

!macro customInstallMode
  ; a ProCut that is there for all users stays where it is; Windows then asks for permission
  ${If} $hasPerMachineInstallation == "1"
    StrCpy $isForceMachineInstall "1"
  ${Else}
    StrCpy $isForceCurrentInstall "1"
  ${EndIf}
!macroend

!macro customPageAfterChangeDir
  Page custom pcSetDir
  !define MUI_PAGE_CUSTOMFUNCTION_SHOW pcProgress
!macroend

!macro customInstall
  SetAutoClose true
!macroend

!macro customFinishPage
  Page custom pcDone
!macroend

; the picture, a heading and a line under it
!macro pcTop HEAD LINE
  nsDialogs::Create 1018
  Pop $pcPage
  SetCtlColors $pcPage FFFFFF 0E0F11
  !insertmacro PC Bitmap 0 0 780 330 ""
  StrCpy $pcHero $0
  ${NSD_SetImage} $pcHero "$PLUGINSDIR\hero.bmp" $pcImg
  !insertmacro PC Label 40 356 460 32 "${HEAD}"
  SendMessage $0 ${WM_SETFONT} $pcH1 1
  SetCtlColors $0 FFFFFF 0E0F11
  !insertmacro PC Label 40 394 460 24 "${LINE}"
  SendMessage $0 ${WM_SETFONT} $pcH2 1
  SetCtlColors $0 9A9DA6 0E0F11
  StrCpy $pcPath $0
!macroend

; the bar in $0 in the colours of ProCut
!macro pcGold
  System::Call 'uxtheme::SetWindowTheme(p r0, w " ", w " ")'
  System::Call 'user32::GetWindowLong(p r0, i -20)i.r1'
  IntOp $1 $1 & 0xFFFDFDFF
  System::Call 'user32::SetWindowLong(p r0, i -20, i r1)'
  System::Call 'user32::GetWindowLong(p r0, i -16)i.r1'
  IntOp $1 $1 & 0xFF7FFFFF
  System::Call 'user32::SetWindowLong(p r0, i -16, i r1)'
  System::Call 'user32::SetWindowPos(p r0, p 0, i 0, i 0, i 0, i 0, i 0x37)'
  SendMessage $0 0x409 0 0x2834F0
  SendMessage $0 0x2001 0 0x2C2A2A
!macroend

!macro customHeader
Function pcGui
  InitPluginsDir
  System::Call 'user32::GetDC(p 0)p.r0'
  System::Call 'gdi32::GetDeviceCaps(p r0, i 88)i.r1'
  System::Call 'user32::ReleaseDC(p 0, p r0)'
  IntOp $1 $1 * 100
  IntOp $1 $1 / 96
  ${If} $1 >= 200
    StrCpy $pcK 200
    !insertmacro pcArt 200
  ${ElseIf} $1 >= 175
    StrCpy $pcK 175
    !insertmacro pcArt 175
  ${ElseIf} $1 >= 150
    StrCpy $pcK 150
    !insertmacro pcArt 150
  ${ElseIf} $1 >= 125
    StrCpy $pcK 125
    !insertmacro pcArt 125
  ${Else}
    StrCpy $pcK 100
    !insertmacro pcArt 100
  ${EndIf}
  StrCpy $pcDir $INSTDIR
  ; a dark title bar
  System::Call 'dwmapi::DwmSetWindowAttribute(p $HWNDPARENT, i 20, *i 1, i 4)'
  ; everything that the usual installer window shows is put away
  !insertmacro pcHide 1
  !insertmacro pcHide 2
  !insertmacro pcHide 3
  !insertmacro pcHide 1028
  !insertmacro pcHide 1256
  !insertmacro pcHide 1034
  !insertmacro pcHide 1035
  !insertmacro pcHide 1036
  !insertmacro pcHide 1037
  !insertmacro pcHide 1038
  !insertmacro pcHide 1039
  !insertmacro pcHide 1045
  !insertmacro pcHide 1046
  SetCtlColors $HWNDPARENT FFFFFF 0E0F11
  ; size of the window around a 780 x 470 inside
  System::Call '*(i,i,i,i)p.r9'
  System::Call 'user32::GetWindowRect(p $HWNDPARENT, p r9)'
  System::Call '*$9(i.r1, i.r2, i.r3, i.r4)'
  System::Call 'user32::GetClientRect(p $HWNDPARENT, p r9)'
  System::Call '*$9(i.r5, i.r6, i.r7, i.r8)'
  System::Free $9
  IntOp $3 $3 - $1
  IntOp $3 $3 - $7
  IntOp $4 $4 - $2
  IntOp $4 $4 - $8
  !insertmacro PX $R3 780
  !insertmacro PX $R4 470
  GetDlgItem $0 $HWNDPARENT 1018
  System::Call 'user32::SetWindowPos(p r0, p 0, i 0, i 0, i $R3, i $R4, i 0x14)'
  IntOp $3 $3 + $R3
  IntOp $4 $4 + $R4
  System::Call 'user32::GetSystemMetrics(i 0)i.r5'
  System::Call 'user32::GetSystemMetrics(i 1)i.r6'
  IntOp $5 $5 - $3
  IntOp $5 $5 / 2
  IntOp $6 $6 - $4
  IntOp $6 $6 / 2
  System::Call 'user32::SetWindowPos(p $HWNDPARENT, p 0, i r5, i r6, i r3, i r4, i 0x14)'
  !insertmacro PX $1 18
  System::Call 'gdi32::CreateFont(i -$1, i 0, i 0, i 0, i 600, i 0, i 0, i 0, i 1, i 0, i 0, i 5, i 0, t "Segoe UI")p.r0'
  StrCpy $pcH1 $0
  !insertmacro PX $1 12
  System::Call 'gdi32::CreateFont(i -$1, i 0, i 0, i 0, i 400, i 0, i 0, i 0, i 1, i 0, i 0, i 5, i 0, t "Segoe UI")p.r0'
  StrCpy $pcH2 $0
FunctionEnd

Function pcWelcome
  ; after the permission the person has already pressed Install
  ${If} ${UAC_IsInnerInstance}
    Abort
  ${EndIf}
  ; virus scanners look at a new program for some seconds before it may start: that happens now, while the person reads
  Exec '"$PLUGINSDIR\pcbar.exe" warm'
  !insertmacro pcTop "Install ProCut" "$pcDir"
  ${If} $hasPerMachineInstallation != "1"
    !insertmacro PC Link 40 420 200 24 "Change folder"
    SendMessage $0 ${WM_SETFONT} $pcH2 1
    SetCtlColors $0 E4E4E8 0E0F11
    ${NSD_OnClick} $0 pcFolder
  ${EndIf}
  !insertmacro PC Bitmap 564 372 176 48 ""
  ${NSD_SetImage} $0 "$PLUGINSDIR\install.bmp" $pcImg2
  ${NSD_OnClick} $0 pcNext
  nsDialogs::Show
  ${NSD_FreeImage} $pcImg
  ${NSD_FreeImage} $pcImg2
FunctionEnd

Function pcNext
  Pop $0
  SendMessage $HWNDPARENT 0x408 1 0
FunctionEnd

Function pcFolder
  Pop $0
  nsDialogs::SelectFolderDialog "Choose where ProCut is installed" "$pcDir"
  Pop $0
  ${If} $0 != error
  ${AndIf} $0 != ""
    ClearErrors
    CreateDirectory "$0\ProCut"
    ${If} ${Errors}
      MessageBox MB_OK|MB_ICONINFORMATION "Windows does not allow installing there. Choose another folder."
    ${Else}
      StrCpy $pcDir "$0\ProCut"
      ${NSD_SetText} $pcPath "$pcDir"
    ${EndIf}
  ${EndIf}
FunctionEnd

; the chosen folder counts, whatever was set in between
Function pcSetDir
  StrCpy $INSTDIR $pcDir
  ${If} ${UAC_IsInnerInstance}
    !insertmacro customCheckAppRunning
  ${EndIf}
  Abort
FunctionEnd

Function pcProgress
  FindWindow $pcInner "#32770" "" $HWNDPARENT
  !insertmacro PX $R3 780
  !insertmacro PX $R4 470
  System::Call 'user32::SetWindowPos(p $pcInner, p 0, i 0, i 0, i $R3, i $R4, i 0x14)'
  SetCtlColors $pcInner FFFFFF 0E0F11
  GetDlgItem $0 $pcInner 1006
  ShowWindow $0 0
  GetDlgItem $0 $pcInner 1016
  ShowWindow $0 0
  GetDlgItem $0 $pcInner 1027
  ShowWindow $0 0
  ; picture
  !insertmacro PX $R4 330
  System::Call 'user32::LoadImage(p 0, t "$PLUGINSDIR\hero.bmp", i 0, i 0, i 0, i 0x10)p.r1'
  System::Call 'user32::CreateWindowEx(i 0, t "STATIC", t "", i 0x5000000E, i 0, i 0, i $R3, i $R4, p $pcInner, p 0, p 0, p 0)p.r0'
  SendMessage $0 0x172 0 $1
  ; words
  !insertmacro PX $R1 40
  !insertmacro PX $R2 360
  !insertmacro PX $R3 600
  !insertmacro PX $R4 32
  System::Call 'user32::CreateWindowEx(i 0, t "STATIC", t "Installing ProCut", i 0x50000000, i $R1, i $R2, i $R3, i $R4, p $pcInner, p 0, p 0, p 0)p.r0'
  SendMessage $0 ${WM_SETFONT} $pcH1 1
  SetCtlColors $0 FFFFFF 0E0F11
  ; the usual bar stands still while the big file is unpacked, so one that always moves is shown instead
  GetDlgItem $0 $pcInner 1004
  ShowWindow $0 0
  System::Call 'user32::SetWindowPos(p r0, p 0, i -3000, i -3000, i 0, i 0, i 0x15)'
  !insertmacro PX $R2 402
  !insertmacro PX $R3 700
  !insertmacro PX $R4 22
  System::Call 'user32::CreateWindowEx(i 0, t "msctls_progress32", t "", i 0x50000009, i $R1, i $R2, i $R3, i $R4, p $pcInner, p 0, p 0, p 0)p.r0'
  !insertmacro pcGold
  SendMessage $0 0x40A 1 12
  ; over it: the thick bar with the percent and the time (ci/pcbar.cs); if it cannot start, the thin one stays
  !ifndef ESTIMATED_SIZE
    !define ESTIMATED_SIZE 620000
  !endif
  !insertmacro PX $R1 40
  !insertmacro PX $R2 402
  !insertmacro PX $R3 700
  !insertmacro PX $R4 64
  Exec '"$PLUGINSDIR\pcbar.exe" $pcInner $R1 $R2 $R3 $R4 $pcK ${ESTIMATED_SIZE} "$PLUGINSDIR\7z-out" "$INSTDIR"'
FunctionEnd

Function pcDone
  !insertmacro pcTop "ProCut is installed" "Everything is ready. You will find it on the desktop and in the Start menu."
  !insertmacro PC ProgressBar 40 446 700 10 ""
  !insertmacro pcGold
  SendMessage $0 0x402 100 0
  !insertmacro PC Bitmap 564 372 176 48 ""
  ${NSD_SetImage} $0 "$PLUGINSDIR\open.bmp" $pcImg2
  ${NSD_OnClick} $0 pcOpen
  !insertmacro PC Link 40 420 200 24 "Close"
  SendMessage $0 ${WM_SETFONT} $pcH2 1
  SetCtlColors $0 E4E4E8 0E0F11
  ${NSD_OnClick} $0 pcNext
  nsDialogs::Show
  ${NSD_FreeImage} $pcImg
  ${NSD_FreeImage} $pcImg2
FunctionEnd

Function pcOpen
  Pop $0
  ${StdUtils.ExecShellAsUser} $0 "$launchLink" "open" ""
  SendMessage $HWNDPARENT 0x408 1 0
FunctionEnd
!macroend
!endif
