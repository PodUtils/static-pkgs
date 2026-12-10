; The overlay installer of tailscale-ws for Windows amd64 (T-033).
; build.sh compiles it with makensis of the [[dep]] nsis:
;
;   makensis -DRELEASE=R -DVIVERSION=A.B.C.D -DSRC=DIR -DOUTFILE=FILE installer.nsi
;
; DIR holds tailscaled.exe, tailscale.exe and wintun.dll.
; The installer needs the stock Tailscale for Windows in $INSTDIR (default
; $PROGRAMFILES64\Tailscale, or /D=DIR). It stops the service Tailscale,
; keeps each stock file as NAME.prev (see below), copies the files of
; tailscale-ws, writes the manifest tailscale-ws-overlay.txt, writes the
; knobs to %ProgramData%\Tailscale\tailscaled-env.txt only when the
; command line gives them, and starts the service. Command line, for
; example:
;
;   tailscale-ws-RELEASE-windows-amd64-setup.exe /S /TS_PREFER_DERP_REGION=900 /TS_DERP_WS_REGIONS=900
;
; A knob with an empty value (/TS_PREFER_DERP_REGION=) removes its line.
; A knob that the command line does not give keeps its line. There is no
; default region. The uninstaller does not change tailscaled-env.txt.
;
; The files of the overlay (T-039): the manifest
; $INSTDIR\tailscale-ws-overlay.txt has one line "NAME SIZE TIMEHIGH
; TIMELOW" for each file that the installer copied (the size in bytes
; and the last write time, FILETIME, of the copy). An installed file is
; the file of the overlay only when its size and its last write time are
; the same as in its line. An update of the stock Tailscale (the MSI)
; writes new files, so their line is not the same.
; * Install, for each NAME: a stock file (not the file of the overlay)
;   replaces NAME.prev. A file of the overlay keeps NAME.prev. With no
;   manifest and a NAME.prev (an overlay before T-039), NAME.prev stays.
;   The installer deletes the manifest before it copies the files and
;   writes it after the copy.
; * Uninstall, for each NAME.prev: when NAME is the file of the overlay
;   (or there is no manifest, or no NAME), NAME.prev goes back as NAME.
;   When NAME is a stock file, NAME stays and NAME.prev is deleted. Then
;   the uninstaller deletes the manifest.
;
; Exit codes: 2 a bad knob value or no stock Tailscale; 3 the service does
; not start; 4 a file cannot be renamed or deleted; 5 tailscaled-env.txt
; cannot be written; 6 tailscale-ws-overlay.txt cannot be written. The
; first error gives the exit code.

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
!define MANIFEST "tailscale-ws-overlay.txt"

Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Var Params
Var EnvDir

; Set the exit code CODE when no error came before (the first error
; gives the exit code). GetErrorLevel gives -1 before SetErrorLevel.
!macro Fail CODE
  GetErrorLevel $R9
  ${If} $R9 < 1
    SetErrorLevel ${CODE}
  ${EndIf}
!macroend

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
    !insertmacro Fail 3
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

; $R1 = "SIZE TIMEHIGH TIMELOW" of the file $INSTDIR\$0, or "" when the
; file cannot be read. FileSeek gives the size, GetFileTime the last
; write time (FILETIME, two 32-bit halves).
!macro FileIdFunction UN
Function ${UN}FileId
  StrCpy $R1 ""
  ClearErrors
  FileOpen $R2 "$INSTDIR\$0" r
  ${If} ${Errors}
    Return
  ${EndIf}
  FileSeek $R2 0 END $R3
  ${If} ${Errors}
    FileClose $R2
    Return
  ${EndIf}
  FileClose $R2
  ClearErrors
  GetFileTime "$INSTDIR\$0" $R4 $R5
  ${IfNot} ${Errors}
    StrCpy $R1 "$R3 $R4 $R5"
  ${EndIf}
FunctionEnd

; $R0 = 1 when the file $INSTDIR\$0 is the file of the overlay (its line
; in the manifest), 0 when it is not, ? when there is no manifest.
Function ${UN}IsOverlay
  Call ${UN}FileId
  StrCpy $R0 "?"
  ClearErrors
  FileOpen $R2 "$INSTDIR\${MANIFEST}" r
  ${If} ${Errors}
    Return
  ${EndIf}
  StrCpy $R0 0
  ${If} $R1 != ""
    ${Do}
      ClearErrors
      FileRead $R2 $R3
      ${If} ${Errors}
        ${ExitDo}
      ${EndIf}
      ${If} $R3 == "$0 $R1$\r$\n"
        StrCpy $R0 1
        ${ExitDo}
      ${EndIf}
    ${Loop}
  ${EndIf}
  FileClose $R2
FunctionEnd
!macroend
!insertmacro FileIdFunction ""
!insertmacro FileIdFunction "un."

; Keep the stock file $INSTDIR\$0 as $0.prev. A stock file replaces an
; old $0.prev; a file of the overlay keeps $0.prev (T-039). A file in
; use stops the installer.
Function KeepStock
  ${IfNot} ${FileExists} "$INSTDIR\$0"
    Return
  ${EndIf}
  Call IsOverlay
  ${If} $R0 == 1
    DetailPrint "$0 is the file of the overlay: keep $0.prev"
    Return
  ${EndIf}
  ${If} ${FileExists} "$INSTDIR\$0.prev"
    ${If} $R0 == "?"
      DetailPrint "No ${MANIFEST}: keep $0.prev (an overlay before T-039)"
      Return
    ${EndIf}
    ClearErrors
    Delete "$INSTDIR\$0.prev"
    ${If} ${Errors}
      MessageBox MB_ICONSTOP "Cannot delete $INSTDIR\$0.prev." /SD IDOK
      SetErrorLevel 4
      Quit
    ${EndIf}
    DetailPrint "Deleted the old $0.prev: $0 is a newer stock file"
  ${EndIf}
  ClearErrors
  Rename "$INSTDIR\$0" "$INSTDIR\$0.prev"
  ${If} ${Errors}
    MessageBox MB_ICONSTOP "Cannot rename $INSTDIR\$0 (in use?)." /SD IDOK
    SetErrorLevel 4
    Quit
  ${EndIf}
  DetailPrint "Kept the stock $0 as $0.prev"
FunctionEnd

; Write the manifest: one line for each file of the overlay. On an
; error, no manifest stays (the next install then keeps each NAME.prev).
Function WriteManifest
  ClearErrors
  FileOpen $R6 "$INSTDIR\${MANIFEST}.new" w
  ${If} ${Errors}
    Goto fail
  ${EndIf}
  FileWrite $R6 "# tailscale-ws ${RELEASE}: the files of the overlay (NAME SIZE TIMEHIGH TIMELOW)$\r$\n"
  ${ForEach} $R7 0 2 + 1
    ${If} $R7 == 0
      StrCpy $0 tailscaled.exe
    ${ElseIf} $R7 == 1
      StrCpy $0 tailscale.exe
    ${Else}
      StrCpy $0 wintun.dll
    ${EndIf}
    Call FileId
    ${If} $R1 == ""
      FileClose $R6
      Goto fail
    ${EndIf}
    ClearErrors
    FileWrite $R6 "$0 $R1$\r$\n"
    ${If} ${Errors}
      FileClose $R6
      Goto fail
    ${EndIf}
  ${Next}
  FileClose $R6
  Delete "$INSTDIR\${MANIFEST}"
  ClearErrors
  Rename "$INSTDIR\${MANIFEST}.new" "$INSTDIR\${MANIFEST}"
  ${IfNot} ${Errors}
    DetailPrint "Wrote $INSTDIR\${MANIFEST}"
    Return
  ${EndIf}
  fail:
  Delete "$INSTDIR\${MANIFEST}.new"
  Delete "$INSTDIR\${MANIFEST}"
  DetailPrint "Cannot write $INSTDIR\${MANIFEST}"
  !insertmacro Fail 6
FunctionEnd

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
    !insertmacro Fail 5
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
    !insertmacro Fail 5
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
  StrCpy $0 tailscaled.exe
  Call KeepStock
  StrCpy $0 tailscale.exe
  Call KeepStock
  StrCpy $0 wintun.dll
  Call KeepStock
  ; No manifest while the files change: a stop here keeps each NAME.prev.
  ClearErrors
  Delete "$INSTDIR\${MANIFEST}"
  ${If} ${Errors}
    MessageBox MB_ICONSTOP "Cannot delete $INSTDIR\${MANIFEST}." /SD IDOK
    SetErrorLevel 4
    Quit
  ${EndIf}
  SetOutPath "$INSTDIR"
  SetOverwrite on
  File "${SRC}\tailscaled.exe"
  File "${SRC}\tailscale.exe"
  File "${SRC}\wintun.dll"
  Call WriteManifest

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

; Put the stock file $0.prev back as $0 when $0 is the file of the
; overlay, when there is no manifest, or when there is no $0. When $0 is
; a stock file (an update of the stock Tailscale), keep $0 and delete
; $0.prev (T-039).
Function un.RestoreStock
  ${IfNot} ${FileExists} "$INSTDIR\$0.prev"
    Return
  ${EndIf}
  StrCpy $R0 1
  ${If} ${FileExists} "$INSTDIR\$0"
    Call un.IsOverlay
  ${EndIf}
  ClearErrors
  ${If} $R0 == 0
    Delete "$INSTDIR\$0.prev"
    ${If} ${Errors}
      DetailPrint "Cannot delete $INSTDIR\$0.prev"
      !insertmacro Fail 4
    ${Else}
      DetailPrint "Kept the newer stock $0, deleted $0.prev"
    ${EndIf}
    Return
  ${EndIf}
  Delete "$INSTDIR\$0"
  ClearErrors
  Rename "$INSTDIR\$0.prev" "$INSTDIR\$0"
  ${If} ${Errors}
    DetailPrint "Cannot put back $INSTDIR\$0.prev"
    !insertmacro Fail 4
  ${Else}
    DetailPrint "Put back the stock $0"
  ${EndIf}
FunctionEnd

Section "Uninstall"
  !insertmacro StopService
  StrCpy $0 tailscaled.exe
  Call un.RestoreStock
  StrCpy $0 tailscale.exe
  Call un.RestoreStock
  StrCpy $0 wintun.dll
  Call un.RestoreStock
  ; A failed restore keeps the manifest: the uninstaller can run again.
  GetErrorLevel $R9
  ${If} $R9 < 1
    Delete "$INSTDIR\${MANIFEST}"
  ${EndIf}
  Delete "$INSTDIR\${UNINST}"
  DeleteRegKey HKLM "${REGKEY}"
  !insertmacro StartService
SectionEnd
