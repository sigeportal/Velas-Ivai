# PDV Mercados

Sistema de PDV para mercados e conveniencias com arquitetura dividida em backend Delphi e frontend Flutter.

## Visao geral

- Backend: API em Delphi (Horse + PortalORM) com banco Firebird 2.5.
- Frontend: Aplicacao Flutter para operacao de caixa e gestao.
- Escopo atual: operacao 100% online.

## Estrutura do repositorio

- backend/: API, servicos e projetos Delphi (Console/Windows Service).
- frontend/: aplicativo Flutter (Android/Web/Desktop).
- banco_exemplo/: scripts e metadados de referencia do banco.
- imagens/: referencias visuais e ativos de apoio.

## Requisitos

### Backend

- Delphi (versao compativel com os projetos em backend/ServidorConsole e backend/ServidorWinService)
- Firebird 2.5
- Dependencias gerenciadas via Boss (quando aplicavel)

### Frontend

- Flutter SDK (canal estavel)
- Dart SDK (incluso no Flutter)
- Navegador Chrome para testes Web

## Como executar

### 1) Backend

1. Entre em backend/.
2. Abra backend/ServidorConsole/ServidorConsole.dproj no Delphi.
3. Ajuste configuracoes de conexao com banco Firebird.
4. Compile e execute o servidor.

Consulte detalhes adicionais em backend/README.md.

### 2) Frontend

1. Entre em frontend/.
2. Instale dependencias:

```bash
flutter pub get
```

3. Execute em Web:

```bash
flutter run -d chrome
```

4. Execute em ambiente desktop/mobile conforme necessidade.

Consulte detalhes adicionais em frontend/README.md.

## Padroes operacionais

- Atalhos de teclado priorizados para operacao de caixa.
- Temas e logos configuraveis pela tela de configuracoes.
- Persistencia local de configuracoes do frontend via SharedPreferences.

## Observacoes

- Este repositorio foi configurado para versionar apenas backend/ e frontend/ pela raiz.
- Itens auxiliares fora desses modulos devem permanecer ignorados conforme .gitignore.
