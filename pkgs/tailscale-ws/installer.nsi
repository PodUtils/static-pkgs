; The overlay installer of tailscale-ws for Windows amd64 (T-033).
; build.sh compiles it with makensis of the [[dep]] nsis:
;
;   makensis -DRELEASE=R -DVIVERSION=A.B.C.D -DSRC=DIR -DOUTFILE=FILE installer.nsi
;
; DIR holds tailscaled.exe, tailscale.exe and wintun.dll.
; The installer needs the stock Tailscale for Windows in $INSTDIR (default
; $PROGRAMFILES64\Tailscale, or /D=DIR). It stops the service Tailscale,
; renames each stock file to NAME.prev (only when NAME.prev is not there),
; copies the files of tailscale-ws, writes the knobs to
; %ProgramData%\Tailscale\tailscaled-env.txt only when the command line
; gives them, and starts the service. Command line, for example:
;
;   tailscale-ws-RELEASE-windows-amd64-setup.exe /S /TS_PREFER_DERP_REGION=900 /TS_DERP_WS_REGIONS=900
;
; A knob with an empty value (/TS_PREFER_DERP_REGION=) removes its line.
; A knob that the command line does not give keeps its line. There is no
; default region. The uninstaller stops the service, puts each NAME.prev
; back as NAME and starts the service; it does not change
; tailscaled-env.txt.
;
; Exit codes: 2 a bad knob value or no stock Tailscale; 3 the service does
; not start; 4 a file cannot be renamed; 5 tailscaled-env.txt cannot be
; written.

Unicode true
SetCompressor /SOLID zlib
SetDateSave off
RequestExecutionLevel admin
ManifestSupportedOS all
Name "tailscale-ws ${RELEASE}"
OutFile "${OUTFILE}"
InstallDir "$PROGRAMFILES64\Tailscale"
ShowInstDetails show
ShowUninstDetails show
VIProductVersion "${VIVERSION}"
VIAddVersionKey "ProductName" "tailscale-ws"
VIAddVersionKey "ProductVersion" "${RELEASE}"
VIAddVersionKey "FileVersion" "${RELEASE}"
VIAddVersionKey "FileDescription" "tailscale-ws ${RELEASE} overlay installer"
VIAddVersionKey "LegalCopyright" "Tailscale Inc & contributors (BSD-3-Clause); wintun.dll: WireGuard LLC"

!include LogicLib.nsh
!include FileFunc.nsh
!include x64.nsh
!include StrFunc.nsh
${StrLoc}

!define UNINST "tailscale-ws-uninstall.exe"
!define REGKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\tailscale-ws"
!define ENVDIR "$EnvDir\Tailscale"

Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Var Params
Var EnvDir

; Stop the service Tailscale. net stop waits until the service stops; an
; exit code that is not 0 is the state "not started" (2: no service).
!macro StopService
  DetailPrint "Stop the service Tailscale"
  nsExec::ExecToLog '"$SYSDIR\net.exe" stop Tailscale'
  Pop $0
  DetailPrint "net stop Tailscale: $0"
!macroend

!macro StartService
  DetailPrint "Start the service Tailscale"
  nsExec::ExecToLog '"$SYSDIR\net.exe" start Tailscale'
  Pop $0
  ${If} $0 != 0
    DetailPrint "net start Tailscale: exit $0"
    SetErrorLevel 3
  ${EndIf}
!macroend

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "tailscale-ws needs Windows amd64." /SD IDOK
    Abort
  ${EndIf}
  ${DisableX64FSRedirection}
  SetRegView 64
  ${GetParameters} $Params
  ReadEnvStr $EnvDir ProgramData
  ${If} $EnvDir == ""
    MessageBox MB_ICONSTOP "No ProgramData in the environment." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Function un.onInit
  ${DisableX64FSRedirection}
  SetRegView 64
FunctionEnd

; Keep the stock file $INSTDIR\NAME as NAME.prev (once), then remove NAME.
; A file in use stops the installer.
!macro KeepStock NAME
  ${If} ${FileExists} "$INSTDIR\${NAME}"
    ${IfNot} ${FileExists} "$INSTDIR\${NAME}.prev"
      ClearErrors
      Rename "$INSTDIR\${NAME}" "$INSTDIR\${NAME}.prev"
      ${If} ${Errors}
        MessageBox MB_ICONSTOP "Cannot rename $INSTDIR\${NAME} (in use?)." /SD IDOK
        SetErrorLevel 4
        Quit
      ${EndIf}
      DetailPrint "Kept the stock ${NAME} as ${NAME}.prev"
    ${EndIf}
  ${EndIf}
!macroend

; Check that the value $1 of the knob $0 has only the characters $2 (an
; empty value is correct). A bad value stops the installer.
Function CheckValue
  StrLen $3 $1
  StrCpy $4 0
  ${DoWhile} $4 < $3
    StrCpy $5 $1 1 $4
    ${StrLoc} $6 $2 $5 ">"
    ${If} $6 == ""
      MessageBox MB_ICONSTOP "The value '$1' of $0 is not correct." /SD IDOK
      SetErrorLevel 2
      Quit
    ${EndIf}
    IntOp $4 $4 + 1
  ${Loop}
FunctionEnd

; Copy each line of tailscaled-env.txt that does not set the knob $0 to
; the file of the handle $7 (tailscaled-env.txt.new). When the last
; copied line has no line end, CR LF follows it: the line of the knob
; must not join it.
Function CopyOtherLines
  StrLen $3 "$0="
  StrCpy $6 "$\n"
  ClearErrors
  FileOpen $8 "${ENVDIR}\tailscaled-env.txt" r
  ${IfNot} ${Errors}
    ${Do}
      ClearErrors
      FileRead $8 $9
      ${If} ${Errors}
        ${ExitDo}
      ${EndIf}
      StrCpy $5 $9 $3
      ${If} $5 != "$0="
        FileWrite $7 $9
        StrCpy $6 $9 1 -1
      ${EndIf}
    ${Loop}
    FileClose $8
    ${If} $6 != "$\n"
      FileWrite $7 "$\r$\n"
    ${EndIf}
  ${EndIf}
FunctionEnd

; Set the knob $0 from the command line, with the characters $2.
Function SetKnob
  ClearErrors
  ${GetOptions} $Params "/$0=" $1
  ${If} ${Errors}
    Return
  ${EndIf}
  Call CheckValue
  CreateDirectory "${ENVDIR}"
  ClearErrors
  FileOpen $7 "${ENVDIR}\tailscaled-env.txt.new" w
  ${If} ${Errors}
    DetailPrint "Cannot write ${ENVDIR}\tailscaled-env.txt.new: no change of $0"
    SetErrorLevel 5
    Return
  ${EndIf}
  Call CopyOtherLines
  ${If} $1 != ""
    FileWrite $7 "$0=$1$\r$\n"
    DetailPrint "tailscaled-env.txt: $0=$1"
  ${Else}
    DetailPrint "tailscaled-env.txt: no $0"
  ${EndIf}
  FileClose $7
  Delete "${ENVDIR}\tailscaled-env.txt"
  ClearErrors
  Rename "${ENVDIR}\tailscaled-env.txt.new" "${ENVDIR}\tailscaled-env.txt"
  ${If} ${Errors}
    DetailPrint "Cannot replace ${ENVDIR}\tailscaled-env.txt: the new file is tailscaled-env.txt.new"
    SetErrorLevel 5
  ${EndIf}
FunctionEnd

Section "tailscale-ws"
  ${IfNot} ${FileExists} "$INSTDIR\tailscaled.exe"
    MessageBox MB_ICONSTOP "No Tailscale in $INSTDIR: install the stock Tailscale for Windows first." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  ; Check each knob before a change.
  StrCpy $2 "0123456789,"
  StrCpy $0 TS_DERP_WS_REGIONS
  ClearErrors
  ${GetOptions} $Params "/$0=" $1
  ${IfNot} ${Errors}
    Call CheckValue
  ${EndIf}
  StrCpy $2 "0123456789"
  ${ForEach} $R0 0 1 + 1
    ${If} $R0 == 0
      StrCpy $0 TS_DERP_WRITE_QUEUE_DEPTH
    ${Else}
      StrCpy $0 TS_PREFER_DERP_REGION
    ${EndIf}
    ClearErrors
    ${GetOptions} $Params "/$0=" $1
    ${IfNot} ${Errors}
      Call CheckValue
    ${EndIf}
  ${Next}

  !insertmacro StopService
  !insertmacro KeepStock tailscaled.exe
  !insertmacro KeepStock tailscale.exe
  !insertmacro KeepStock wintun.dll
  SetOutPath "$INSTDIR"
  SetOverwrite on
  File "${SRC}\tailscaled.exe"
  File "${SRC}\tailscale.exe"
  File "${SRC}\wintun.dll"

  StrCpy $2 "0123456789,"
  StrCpy $0 TS_DERP_WS_REGIONS
  Call SetKnob
  StrCpy $2 "0123456789"
  StrCpy $0 TS_DERP_WRITE_QUEUE_DEPTH
  Call SetKnob
  StrCpy $0 TS_PREFER_DERP_REGION
  Call SetKnob

  WriteUninstaller "$INSTDIR\${UNINST}"
  WriteRegStr HKLM "${REGKEY}" "DisplayName" "tailscale-ws ${RELEASE} (overlay of Tailscale)"
  WriteRegStr HKLM "${REGKEY}" "DisplayVersion" "${RELEASE}"
  WriteRegStr HKLM "${REGKEY}" "UninstallString" '"$INSTDIR\${UNINST}"'
  WriteRegStr HKLM "${REGKEY}" "QuietUninstallString" '"$INSTDIR\${UNINST}" /S'
  WriteRegDWORD HKLM "${REGKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${REGKEY}" "NoRepair" 1
  !insertmacro StartService
SectionEnd

; Put the stock file NAME.prev back as NAME.
!macro RestoreStock NAME
  ${If} ${FileExists} "$INSTDIR\${NAME}.prev"
    Delete "$INSTDIR\${NAME}"
    ClearErrors
    Rename "$INSTDIR\${NAME}.prev" "$INSTDIR\${NAME}"
    ${If} ${Errors}
      DetailPrint "Cannot put back $INSTDIR\${NAME}.prev"
      SetErrorLevel 4
    ${Else}
      DetailPrint "Put back the stock ${NAME}"
    ${EndIf}
  ${EndIf}
!macroend

Section "Uninstall"
  !insertmacro StopService
  !insertmacro RestoreStock tailscaled.exe
  !insertmacro RestoreStock tailscale.exe
  !insertmacro RestoreStock wintun.dll
  Delete "$INSTDIR\${UNINST}"
  DeleteRegKey HKLM "${REGKEY}"
  !insertmacro StartService
SectionEnd
