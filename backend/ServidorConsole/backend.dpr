program backend;

{$APPTYPE CONSOLE}
{$R *.res}

uses
  System.SysUtils,
  Horse,
  Horse.CORS,
  Horse.Jhonson,
  Horse.HandleException,
  Horse.Logger,
  Horse.Logger.Provider.Console,
  Horse.ServerStatic,
  Horse.GBSwagger,
  System.JSON,
  UnitComanda.Model in '..\Shared\Model\UnitComanda.Model.pas',
  UnitComplemento.Model in '..\Shared\Model\UnitComplemento.Model.pas',
  UnitFuncoesComuns.Controller in '..\..\..\FormsComuns\Classes\ServidoresUtils\Utils\UnitFuncoesComuns.Controller.pas',
  UnitFuncoesComuns in '..\..\..\FormsComuns\Classes\ServidoresUtils\Utils\UnitFuncoesComuns.pas',
  UnitFunctions in '..\..\..\FormsComuns\Classes\ServidoresUtils\Utils\UnitFunctions.pas',
  UnitVendas.Model in '..\Shared\Model\Vendas\UnitVendas.Model.pas',
  UnitVendas.Controller in '..\Shared\Model\Vendas\UnitVendas.Controller.pas',
  UnitVenEst.Model in '..\Shared\Model\VenEst\UnitVenEst.Model.pas',
  UnitOperacoes.Strategy.Interfaces in '..\Shared\Model\Operacoes Strategy\UnitOperacoes.Strategy.Interfaces.pas',
  UnitPedFat.Model in '..\..\..\FormsComuns\Classes\PedFat\UnitPedFat.Model.pas',
  UnitPF_Parcela.Model in '..\..\..\FormsComuns\Classes\PF_Parcela\UnitPF_Parcela.Model.pas',
  UnitTipoPgm.Model in '..\..\..\FormsComuns\Classes\TipoPgm\UnitTipoPgm.Model.pas',
  UnitOperacao.Venda in '..\Shared\Model\Operacoes Strategy\Venda\UnitOperacao.Venda.pas',
  UnitProdutos.Model in '..\Shared\Model\Produtos\UnitProdutos.Model.pas',
  UnitHisPro.Model in '..\..\..\FormsComuns\Classes\HisPro\UnitHisPro.Model.pas',
  UnitTotalizador.Model in '..\..\..\FormsComuns\Classes\Totalizadores\UnitTotalizador.Model.pas',
  UnitFaturamento.Model in '..\..\..\FormsComuns\Classes\Faturamentos\UnitFaturamento.Model.pas',
  UnitRecebimentos.Model in '..\..\..\FormsComuns\Classes\Recebimentos\UnitRecebimentos.Model.pas',
  UnitRecPgm.Model in '..\..\..\FormsComuns\Classes\RecPgm\UnitRecPgm.Model.pas',
  UnitMovimentacoes.Model in '..\..\..\FormsComuns\Classes\Movimentacoes\UnitMovimentacoes.Model.pas',
  UnitCaixa.Model in '..\..\..\FormsComuns\Classes\Caixa\UnitCaixa.Model.pas',
  UnitNiveis.Model in '..\Shared\Model\Niveis\UnitNiveis.Model.pas',
  UnitClientes.Model in '..\Shared\Model\Clientes\UnitClientes.Model.pas',
  UnitClientes.Controller in '..\Shared\Model\Clientes\UnitClientes.Controller.pas',
  UnitVeOpcoes.Model in '..\Shared\Model\VeOpcoes\UnitVeOpcoes.Model.pas',
  UnitEmpresa.Model in '..\..\..\FormsComuns\Classes\Empresa\UnitEmpresa.Model.pas',
  UnitEmpresa.Controller in '..\..\..\FormsComuns\Classes\Empresa\UnitEmpresa.Controller.pas',
  UnitDataset.Controller in '..\..\..\FormsComuns\Classes\ServidoresUtils\Utils\UnitDataset.Controller.pas',
  UnitCpAdicionais.Model in '..\Shared\Model\CpAdicionais\UnitCpAdicionais.Model.pas',
  UnitCpOpcoes.Model in '..\Shared\Model\CpOpcoes\UnitCpOpcoes.Model.pas',
  UnitGrades.Model in '..\Shared\Model\Grades\UnitGrades.Model.pas',
  UnitDAV.Model in '..\..\..\FormsComuns\Classes\DAV\UnitDAV.Model.pas',
  UnitVeAdicionais.Model in '..\Shared\Model\VeAdicionais\UnitVeAdicionais.Model.pas',
  UnitAdicionais.Model in '..\Shared\Model\Adicionais\UnitAdicionais.Model.pas',
  UnitGrades.Controller in '..\Shared\Controllers\Grades\UnitGrades.Controller.pas',
  UnitTamanho.Model in '..\Shared\Model\Tamanhos\UnitTamanho.Model.pas',
  UnitGrupos.Model in '..\Shared\Model\Grupos\UnitGrupos.Model.pas',
  UnitSubGrupos.Model in '..\Shared\Model\SubGrupos\UnitSubGrupos.Model.pas',
  UnitModelos.Model in '..\Shared\Model\Modelos\UnitModelos.Model.pas',
  UnitTamanho.Controller in '..\Shared\Controllers\Tamanhos\UnitTamanho.Controller.pas',
  UnitGrupos.Controller in '..\Shared\Controllers\Grupos\UnitGrupos.Controller.pas',
  UnitSubGrupos.Controller in '..\Shared\Controllers\SubGrupos\UnitSubGrupos.Controller.pas',
  UnitModelos.Controller in '..\Shared\Controllers\Modelos\UnitModelos.Controller.pas',
  UnitLogin.Controller in '..\..\..\FormsComuns\Classes\ServidoresUtils\Utils\UnitLogin.Controller.pas',
  UnitDatabase in '..\..\..\FormsComuns\Classes\ServidoresUtils\Database\UnitDatabase.pas',
  UnitConstants in '..\..\..\FormsComuns\Classes\ServidoresUtils\Utils\UnitConstants.pas',
  Cidades.Controller in '..\Shared\Controllers\Cidades.Controller.pas',
  Comandas.Controller in '..\Shared\Controllers\Comandas.Controller.pas',
  Complementos.Controller in '..\Shared\Controllers\Complementos.Controller.pas',
  ConciliacaoFiscal.Controller in '..\Shared\Controllers\ConciliacaoFiscal.Controller.pas',
  Dashboard.Controller in '..\Shared\Controllers\Dashboard.Controller.pas',
  Davs.Controller in '..\Shared\Controllers\Davs.Controller.pas',
  Estoque.Controller in '..\Shared\Controllers\Estoque.Controller.pas',
  FluxoCaixa.Controller in '..\Shared\Controllers\FluxoCaixa.Controller.pas',
  Fornecedores.Controller in '..\Shared\Controllers\Fornecedores.Controller.pas',
  Mesas.Controller in '..\Shared\Controllers\Mesas.Controller.pas',
  Permissoes.Controller in '..\Shared\Controllers\Permissoes.Controller.pas',
  Pix.Controller in '..\Shared\Controllers\Pix.Controller.pas',
  Produtos.Controller in '..\Shared\Controllers\Produtos.Controller.pas',
  RecepcaoTransferencias.Controller in '..\Shared\Controllers\RecepcaoTransferencias.Controller.pas',
  Relatorios.Controller in '..\Shared\Controllers\Relatorios.Controller.pas',
  UnitControleSenhas.Controller in '..\Shared\Controllers\UnitControleSenhas.Controller.pas',
  UnitFuncionarios.Controller in '..\Shared\Controllers\Funcionarios\UnitFuncionarios.Controller.pas',
  ZebraEtiquetas.Controller in '..\Shared\Controllers\ZebraEtiquetas.Controller.pas',
  UnitFuncionarios.Model in '..\Shared\Model\Funcionarios\UnitFuncionarios.Model.pas';

var
  LLogFileConfig: THorseLoggerConsoleConfig;
  Ocultar: string;
  
begin
  // ReportMemoryLeaksOnShutdown := True;
  LLogFileConfig := THorseLoggerConsoleConfig.New.SetLogFormat('${request_clientip} [${time}] ${response_status}');
  try
    THorseLoggerManager.RegisterProvider(THorseLoggerProviderConsole.New());
    // middlewares
    THorse.Use(CORS);
    THorse.Use(Jhonson);
    THorse.Use(THorseLoggerManager.HorseCallback);
    THorse.Use(HandleException);
//    THorse.Use(ServerStatic('site'));
    THorse.Use(HorseSwagger); // Access http://localhost:9000/swagger/doc/html

    // Inicio setup Documentacao
    Swagger
      .BasePath('v1')
      .Info
        .Title('Servidor PDV Mercados')
        .Description('API Horse para o Sistema de PDV Mercados')
        .Contact
          .Name('Portal.com')
          .Email('portalsoft.com@gmail.com')
          .URL('http://www.portalsoft.net.br')
        .&End
      .&End
    .&End;

    // Controllers
    TDatasetController.Router;
    TLoginController.Router;
    TMesasController.Registrar;
    TComandasController.Registrar;
    TProdutosController.Registrar;
    TEstoqueController.Registrar;
    TFluxoCaixaController.Registrar;
    TRelatoriosController.Registrar;
    TComplementosController.Registrar;
    TDavsController.Registrar;
    TFuncoesComunsController.Router;
    TVendasController.Router;
    TClientesController.Router;
    TEmpresaController.Router;
    TControleSenhasController.Router;
    TPermissoesController.Registrar;
    TDashboardController.Registrar;
    TZebraEtiquetasController.Registrar;
    TConciliacaoFiscalController.Registrar;
    TCidadesController.Registrar;
    TRecepcaoTransferenciasController.Registrar;
    TPixController.Registrar;
    TSubGruposController.Router;
    TGruposController.Router;
    TTamanhoController.Router;
    TGradesController.Router;
    TModelosController.Router;
    TFornecedoresController.Registrar;
    TFuncionariosController.Router;

    THorse.Get('/health',
      procedure(Req: THorseRequest; Res: THorseResponse; Next: TProc)
      begin
        Res.Send<TJSONObject>(
          TJSONObject.Create
            .AddPair('status', 'ok')
            .AddPair('app', 'API PDV Mercados')
        );
      end
    );

    THorse.Listen(ObterPorta,
      procedure
      begin
        Writeln('.::Servidor PDV Portal::.');
        Writeln('Servidor rodando na porta ' + THorse.Port.ToString);
        Writeln('Swagger: http://localhost:' + THorse.Port.ToString + '/swagger/doc/html');
        Writeln('BD: '+ TConstants.BancoDados);
        Writeln('BD Contabil: ' + TConstants.BancoDadosFiscal);
      end
    );
  except
    on E: Exception do
      Writeln('Erro ao iniciar o servidor: ' + E.Message);
  end;
end.
