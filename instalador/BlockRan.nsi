; BlockRan - instalador. Compilar com NSIS 3: makensis -INPUTCHARSET UTF8 instalador/BlockRan.nsi
Unicode true
!define NOME    "BlockRan"
!define VERSAO  "2.0.0"
!define CHAVE   "Software\Microsoft\Windows\CurrentVersion\Uninstall\${NOME}"

Name "${NOME}"
OutFile "..\dist\BlockRan-Instalador.exe"
RequestExecutionLevel admin
InstallDir "$PROGRAMFILES64\${NOME}"
SetCompressor /SOLID lzma
ManifestDPIAware true
ShowInstDetails show
ShowUninstDetails show
BrandingText "${NOME} ${VERSAO} | Ranelho Dev"

VIProductVersion "${VERSAO}.0"
VIAddVersionKey "ProductName" "${NOME}"
VIAddVersionKey "FileDescription" "Instalador do ${NOME}"
VIAddVersionKey "FileVersion" "${VERSAO}"
VIAddVersionKey "ProductVersion" "${VERSAO}"
VIAddVersionKey "CompanyName" "Ranelho Dev"
VIAddVersionKey "LegalCopyright" "Ranelho Dev"

!include MUI2.nsh
!include nsDialogs.nsh
!include LogicLib.nsh
!include x64.nsh

!define MUI_ICON   "arte\blockran.ico"
!define MUI_UNICON "arte\blockran.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "arte\lateral.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "arte\topo.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "arte\topo.bmp"
!define MUI_ABORTWARNING

!define MUI_WELCOMEPAGE_TITLE "Instalação do BlockRan"
!define MUI_WELCOMEPAGE_TEXT "O BlockRan bloqueia sites de conversa e redes sociais no Chrome e no Edge, pela lista definida pela empresa.$\r$\n$\r$\nO aplicativo do WhatsApp instalado no Windows continua liberado.$\r$\n$\r$\nFirefox, Opera, Brave, Vivaldi, Telegram e Discord serão fechados. Salve o que estiver aberto antes de continuar."
!insertmacro MUI_PAGE_WELCOME
Page custom PaginaSenha SairSenha
Page custom PaginaSites SairSites
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "BlockRan instalado"
!define MUI_FINISHPAGE_TEXT "O bloqueio já está ativo. Páginas que já estavam abertas só são bloqueadas depois de reabrir o navegador."
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Fechar o Chrome e o Edge agora (salve antes)"
!define MUI_FINISHPAGE_RUN_FUNCTION FecharNavegadores
!insertmacro MUI_PAGE_FINISH

UninstPage custom un.PaginaSenha un.SairSenha
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

Var PS
Var Senha
Var Campo1
Var Campo2
Var JaInstalado
Var Tabela
Var Fonte
Var Erros

; O instalador e 32 bits: sem o Sysnative ele abriria o PowerShell de 32 bits.
!macro Preparar
  ${If} ${RunningX64}
    StrCpy $PS "$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
    SetRegView 64
  ${Else}
    StrCpy $PS "$SYSDIR\WindowsPowerShell\v1.0\powershell.exe"
  ${EndIf}
  StrCpy $Erros 0
!macroend

; Roda o setup.ps1. A senha vai por variavel de ambiente. Codigo de saida em $1, sempre
; comparado como texto: o nsExec devolve "error" quando nao consegue abrir o programa.
!macro Rodar MODO SCRIPT ACAO
  StrCpy $0 $Senha
  System::Call 'kernel32::SetEnvironmentVariableW(w "BLOCKRAN_SENHA", w r0)'
  nsExec::${MODO} '"$PS" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "${SCRIPT}" -Acao ${ACAO}'
  Pop $1
  System::Call 'kernel32::SetEnvironmentVariableW(w "BLOCKRAN_SENHA", p 0)'
!macroend

!macro ConferirSenha SCRIPT
  !insertmacro Rodar Exec "${SCRIPT}" VerificarSenha
  ${If} $1 S== "2"
    IntOp $Erros $Erros + 1
    ${If} $Erros >= 3
      MessageBox MB_ICONSTOP "Senha incorreta 3 vezes. Nada foi alterado."
      Quit
    ${EndIf}
    MessageBox MB_ICONEXCLAMATION "Senha incorreta ($Erros de 3)."
    ${NSD_SetText} $Campo1 ""
    ${NSD_SetFocus} $Campo1
    Abort
  ${ElseIf} $1 S!= "0"
    MessageBox MB_ICONSTOP "Não consegui conferir a senha (código $1). Nada foi alterado."
    Abort
  ${EndIf}
!macroend

Function .onInit
  !insertmacro Preparar
  ${If} ${RunningX64}
    StrCpy $INSTDIR "$PROGRAMFILES64\${NOME}"
  ${Else}
    StrCpy $INSTDIR "$PROGRAMFILES32\${NOME}"
  ${EndIf}
  StrCpy $JaInstalado 0
  ${If} ${FileExists} "$INSTDIR\config.json"
  ${OrIf} ${FileExists} "$INSTDIR\..\BloqueadorSites\config.json"
    StrCpy $JaInstalado 1
  ${EndIf}
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File "..\src\agente.ps1"
  File "..\src\setup.ps1"
  File "..\src\senha.ps1"
  File "..\src\diagnostico.ps1"
  File "..\src\DIAGNOSTICO.cmd"
  File "..\lista.json"
FunctionEnd

Function PaginaSenha
  ${If} $JaInstalado == 1
    !insertmacro MUI_HEADER_TEXT "Atualizar o BlockRan" "Ele já está instalado neste computador."
  ${Else}
    !insertmacro MUI_HEADER_TEXT "Senha do BlockRan" "Ela será pedida para atualizar ou remover."
  ${EndIf}
  nsDialogs::Create 1018
  Pop $0
  ${If} $JaInstalado == 1
    ${NSD_CreateLabel} 0 0 100% 12u "Digite a senha criada na instalação:"
    Pop $0
    ${NSD_CreatePassword} 0 14u 60% 13u ""
    Pop $Campo1
  ${Else}
    ${NSD_CreateLabel} 0 0 100% 12u "Crie uma senha com pelo menos 8 caracteres:"
    Pop $0
    ${NSD_CreatePassword} 0 14u 60% 13u ""
    Pop $Campo1
    ${NSD_CreateLabel} 0 36u 100% 12u "Repita a senha:"
    Pop $0
    ${NSD_CreatePassword} 0 50u 60% 13u ""
    Pop $Campo2
    ${NSD_CreateLabel} 0 76u 100% 30u "Guarde em lugar seguro: não há como recuperar. Use uma senha diferente da senha do Windows."
    Pop $0
  ${EndIf}
  ${NSD_SetFocus} $Campo1
  nsDialogs::Show
FunctionEnd

Function SairSenha
  ${NSD_GetText} $Campo1 $Senha
  ${If} $JaInstalado == 1
    !insertmacro ConferirSenha "$PLUGINSDIR\setup.ps1"
  ${Else}
    StrLen $0 $Senha
    ${If} $0 < 8
      MessageBox MB_ICONEXCLAMATION "A senha precisa ter pelo menos 8 caracteres."
      Abort
    ${EndIf}
    ${NSD_GetText} $Campo2 $0
    ${If} $0 S!= $Senha
      MessageBox MB_ICONEXCLAMATION "As senhas não são iguais."
      Abort
    ${EndIf}
  ${EndIf}
FunctionEnd

; --- Tela de sites: tabela com caixas de marcar (marcado = bloqueado neste PC)
!define TAB_SETITEMSTATE     0x102B
!define TAB_GETITEMSTATE     0x102C
!define TAB_SETEXTENDEDSTYLE 0x1036
!define TAB_INSERTITEMW      0x104D
!define TAB_INSERTCOLUMNW    0x1061
!define TAB_SETITEMTEXTW     0x1074

; Le uma linha de lista.txt (arquivo aberto em $R0) sem a quebra de linha.
!macro LerLinha SAIDA
  FileReadUTF16LE $R0 ${SAIDA}
  ${Do}
    StrCpy $R9 ${SAIDA} 1 -1
    ${If} $R9 != "$\r"
    ${AndIf} $R9 != "$\n"
      ${Break}
    ${EndIf}
    StrCpy ${SAIDA} ${SAIDA} -1
  ${Loop}
!macroend

!macro Coluna INDICE LARGURA TITULO
  System::Call '*(&w256 "${TITULO}") p .r7'
  System::Call '*(i 14, i 0, i ${LARGURA}, p r7, i 0, i ${INDICE}, i 0, i 0) p .r6'
  SendMessage $Tabela ${TAB_INSERTCOLUMNW} ${INDICE} $6
  System::Free $6
  System::Free $7
!macroend

Function PaginaSites
  !insertmacro MUI_HEADER_TEXT "Sites bloqueados neste PC" "Desmarque o que este setor usa no trabalho."
  !insertmacro Rodar Exec "$PLUGINSDIR\setup.ps1" Listar
  ${If} $1 S!= "0"
  ${OrIfNot} ${FileExists} "$PLUGINSDIR\lista.txt"
    MessageBox MB_ICONSTOP "Não consegui carregar a lista de sites (código $1). Nada foi alterado."
    Quit
  ${EndIf}

  nsDialogs::Create 1018
  Pop $0
  ${NSD_CreateLabel} 0 0 100% 10u "Marcado = bloqueado. Desmarcado = liberado só neste computador."
  Pop $0
  ; WS_EX_CLIENTEDGE; LVS_REPORT, LVS_SINGLESEL, LVS_SHOWSELALWAYS, LVS_NOSORTHEADER
  nsDialogs::CreateControl "SysListView32" ${WS_CHILD}|${WS_VISIBLE}|${WS_TABSTOP}|0x800D ${WS_EX_CLIENTEDGE} 0 13u 100% 112u ""
  Pop $Tabela
  SendMessage $Tabela ${TAB_SETEXTENDEDSTYLE} 0x24 0x24 ; caixas de marcar e linha inteira

  System::Call '*(i 0, i 0, i 0, i 0) p .r6'
  System::Call 'user32::GetClientRect(p $Tabela, p r6)'
  System::Call '*$6(i, i, i .r2, i)'
  System::Free $6
  IntOp $3 $2 * 32
  IntOp $3 $3 / 100
  IntOp $4 $2 - $3
  IntOp $4 $4 - 20
  !insertmacro Coluna 0 $3 "Serviço"
  !insertmacro Coluna 1 $4 "Endereços"

  FileOpen $R0 "$PLUGINSDIR\lista.txt" r
  !insertmacro LerLinha $Fonte
  StrCpy $5 0
  ${Do}
    !insertmacro LerLinha $R1
    ${If} $R1 == ""
      ${Break}
    ${EndIf}
    !insertmacro LerLinha $R2
    !insertmacro LerLinha $R3
    System::Call '*(&w1024 R2) p .r7'
    System::Call '*(i 1, i r5, i 0, i 0, i 0, p r7, i 0, i 0, p 0) p .r6'
    SendMessage $Tabela ${TAB_INSERTITEMW} 0 $6
    System::Free $6
    System::Free $7
    System::Call '*(&w1024 R3) p .r7'
    System::Call '*(i 1, i r5, i 1, i 0, i 0, p r7, i 0, i 0, p 0) p .r6'
    SendMessage $Tabela ${TAB_SETITEMTEXTW} $5 $6
    System::Free $6
    System::Free $7
    ${If} $R1 == 1
      System::Call '*(i 8, i 0, i 0, i 0x2000, i 0xF000, p 0, i 0, i 0, p 0) p .r6'
      SendMessage $Tabela ${TAB_SETITEMSTATE} $5 $6
      System::Free $6
    ${EndIf}
    IntOp $5 $5 + 1
  ${Loop}
  FileClose $R0

  ${If} $Fonte == "central"
    ${NSD_CreateLabel} 0 128u 100% 10u "Lista central carregada agora."
  ${Else}
    ${NSD_CreateLabel} 0 128u 100% 10u "Sem acesso à lista central: esta é a que veio no instalador."
  ${EndIf}
  Pop $0
  nsDialogs::Show
FunctionEnd

; Grava em excecoes.txt os servicos desmarcados.
Function SairSites
  FileOpen $R0 "$PLUGINSDIR\lista.txt" r
  FileOpen $R4 "$PLUGINSDIR\excecoes.txt" w
  FileWriteUTF16LE /BOM $R4 ""
  !insertmacro LerLinha $R1
  StrCpy $5 0
  StrCpy $8 0
  ${Do}
    !insertmacro LerLinha $R1
    ${If} $R1 == ""
      ${Break}
    ${EndIf}
    !insertmacro LerLinha $R2
    !insertmacro LerLinha $R3
    SendMessage $Tabela ${TAB_GETITEMSTATE} $5 0xF000 $6
    ${If} $6 = 0x2000
      IntOp $8 $8 + 1
    ${Else}
      FileWriteUTF16LE $R4 "$R2$\r$\n"
    ${EndIf}
    IntOp $5 $5 + 1
  ${Loop}
  FileClose $R0
  FileClose $R4
  ${If} $8 = 0
    Delete "$PLUGINSDIR\excecoes.txt"
    MessageBox MB_ICONEXCLAMATION "Deixe pelo menos um serviço marcado. Para liberar tudo, remova o BlockRan."
    Abort
  ${EndIf}
FunctionEnd

Section "Instalar"
  !insertmacro Rodar ExecToLog "$PLUGINSDIR\setup.ps1" Instalar
  StrCpy $Senha ""
  ${If} $1 S!= "0"
    SetErrorLevel 1
    MessageBox MB_ICONSTOP "A instalação não terminou. O motivo está na lista de detalhes desta janela." /SD IDOK
    Abort "Instalação interrompida."
  ${EndIf}
  SetOutPath "$INSTDIR"
  File "arte\blockran.ico"
  WriteUninstaller "$INSTDIR\Remover.exe"
  WriteRegStr   HKLM "${CHAVE}" "DisplayName" "${NOME}"
  WriteRegStr   HKLM "${CHAVE}" "DisplayVersion" "${VERSAO}"
  WriteRegStr   HKLM "${CHAVE}" "Publisher" "Ranelho Dev"
  WriteRegStr   HKLM "${CHAVE}" "DisplayIcon" "$INSTDIR\blockran.ico"
  WriteRegStr   HKLM "${CHAVE}" "UninstallString" '"$INSTDIR\Remover.exe"'
  WriteRegDWORD HKLM "${CHAVE}" "NoModify" 1
  WriteRegDWORD HKLM "${CHAVE}" "NoRepair" 1
SectionEnd

Function FecharNavegadores
  nsExec::Exec 'taskkill /F /IM chrome.exe'
  Pop $0
  nsExec::Exec 'taskkill /F /IM msedge.exe'
  Pop $0
FunctionEnd

Function un.onInit
  !insertmacro Preparar
FunctionEnd

Function un.PaginaSenha
  !insertmacro MUI_HEADER_TEXT "Remover o BlockRan" "Os sites voltam a ser liberados neste computador."
  nsDialogs::Create 1018
  Pop $0
  ${NSD_CreateLabel} 0 0 100% 12u "Digite a senha do BlockRan:"
  Pop $0
  ${NSD_CreatePassword} 0 14u 60% 13u ""
  Pop $Campo1
  ${NSD_SetFocus} $Campo1
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:Remover"
  nsDialogs::Show
FunctionEnd

Function un.SairSenha
  ${NSD_GetText} $Campo1 $Senha
  !insertmacro ConferirSenha "$INSTDIR\setup.ps1"
FunctionEnd

Section "Uninstall"
  !insertmacro Rodar ExecToLog "$INSTDIR\setup.ps1" Remover
  StrCpy $Senha ""
  ${If} $1 S!= "0"
    SetErrorLevel 1
    MessageBox MB_ICONSTOP "O BlockRan não foi removido. O motivo está na lista de detalhes desta janela." /SD IDOK
    Abort "Remoção interrompida."
  ${EndIf}
  Delete "$INSTDIR\agente.ps1"
  Delete "$INSTDIR\setup.ps1"
  Delete "$INSTDIR\senha.ps1"
  Delete "$INSTDIR\diagnostico.ps1"
  Delete "$INSTDIR\DIAGNOSTICO.cmd"
  Delete "$INSTDIR\lista.json"
  Delete "$INSTDIR\config.json"
  Delete "$INSTDIR\agente.log"
  Delete "$INSTDIR\agente.log.antigo"
  Delete "$INSTDIR\blockran.ico"
  Delete "$INSTDIR\Remover.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKLM "${CHAVE}"
SectionEnd
