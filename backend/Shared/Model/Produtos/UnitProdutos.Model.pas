unit UnitProdutos.Model;

interface

uses
  {$IFDEF PORTALORM}
  UnitPortalORM.Model, UnitTotalizador.Model;
  {$ELSE}
  UnitBancoDeDados.Model;
  {$ENDIF}

type
  [TRecursoServidor('/produtos')]
  [TNomeTabela('PRODUTOS', 'PRO_CODIGO')]
  TProdutos = class(TTabela)
  private
    { private declarations }
    FCodigo: integer;
    FEst: integer;
    FFor: integer;
    FFabricante: string;
    FQuantidadem: integer;
    FQuantidade: double;
    FValorv: double;
    FValorcm: double;
    FValorc: double;
    FValorl: double;
    FValorf: double;
    FQuantidadef: double;
    FLocal: string;
    FEmbalagem: string;
    FDatauc: TDate;
    FGru: integer;
    FDescricao: string;
    FDataua: TDate;
    FAbc: string;
    FCodbarra: string;
    FValors: double;
    FCodTotalizador: integer;
    FNome: string;
    FEstado: string;
    FGtin: string;
    FIat: string;
    FIppt: string;
    FSit_trib: string;
    FAliqicms_opint: integer;
    FPerc_red_opint: double;
    FUm: integer;
    FCst: string;
    FGenero: integer;
    FTt: integer;
    FNcm: string;
    FCfop: string;
    FEstoque: string;
    FCaminho: string;
    FTipo: string;
    FCest: string;
    FFcp: string;
    FExcecao_ncm: integer;
    FTipo_item: string;
    FBalanca: string;
    FDias_validade: integer;
    FValorv_prazo: double;
    FValidade: string;
    FTexto_semente_tratada: string;
    FCaminho_imagem: string;
    FComo_eh_vendido: string;
    FCod_fiscal: integer;
    FFiscal_gerar: string;
    FEmitir_negativo: string;
    FValor_dinheiro: double;
    FValorp: double;
    FGrupo1: integer;
    FModelo: integer;
    FCor: string;
    FMarca: string;
    FColecao: string;
    FReferencia: string;
    FTotalizador: TTotalizador;
  public
    { public declarations }
    [TCampo('PRO_CODIGO', 'INTEGER NOT NULL PRIMARY KEY')]
    property Codigo: integer read FCodigo write FCodigo;
    [TCampo('PRO_EST', 'INTEGER')]
    property Est: integer read FEst write FEst;
    [TCampo('PRO_FOR', 'SMALLINT')]
    property CodFor: integer read FFor write FFor;
    [TCampo('PRO_FABRICANTE', 'VARCHAR(20)')]
    property Fabricante: string read FFabricante write FFabricante;
    [TCampo('PRO_QUANTIDADEM', 'SMALLINT')]
    property Quantidadem: integer read FQuantidadem write FQuantidadem;
    [TCampo('PRO_QUANTIDADE', 'NUMERIC(9,2)')]
    property Quantidade: double read FQuantidade write FQuantidade;
    [TCampo('PRO_VALORV', 'NUMERIC(9,4)')]
    property Valorv: double read FValorv write FValorv;
    [TCampo('PRO_VALORCM', 'NUMERIC(9,4)')]
    property Valorcm: double read FValorcm write FValorcm;
    [TCampo('PRO_VALORC', 'NUMERIC(9,4)')]
    property Valorc: double read FValorc write FValorc;
    [TCampo('PRO_VALORL', 'NUMERIC(9,4)')]
    property Valorl: double read FValorl write FValorl;
    [TCampo('PRO_VALORF', 'NUMERIC(9,4)')]
    property Valorf: double read FValorf write FValorf;
    [TCampo('PRO_QUANTIDADEF', 'NUMERIC(9,2)')]
    property Quantidadef: double read FQuantidadef write FQuantidadef;
    [TCampo('PRO_LOCAL', 'VARCHAR(20)')]
    property Local: string read FLocal write FLocal;
    [TCampo('PRO_EMBALAGEM', 'VARCHAR(10)')]
    property Embalagem: string read FEmbalagem write FEmbalagem;
    // PRO_DATAUC e PRO_DATAUA mantidos como property para leitura mas sem TCampo de escrita para evitar datas inválidas 30/12/1899
    property Datauc: TDate read FDatauc write FDatauc;
    [TCampo('PRO_GRU', 'SMALLINT')]
    property Gru: integer read FGru write FGru;
    [TCampo('PRO_DESCRICAO', 'VARCHAR(30)')]
    property Descricao: string read FDescricao write FDescricao;
    property Dataua: TDate read FDataua write FDataua;
    [TCampo('PRO_ABC', 'VARCHAR(2)')]
    property Abc: string read FAbc write FAbc;
    [TCampo('PRO_CODBARRA', 'VARCHAR(30)')]
    property Codbarra: string read FCodbarra write FCodbarra;
    [TCampo('PRO_VALORS', 'NUMERIC(9,2)')]
    property Valors: double read FValors write FValors;
    [TCampo('PRO_TOTALIZADOR', 'SMALLINT')]
    property CodTotalizador: integer read FCodTotalizador write FCodTotalizador;
    [TCampo('PRO_NOME', 'VARCHAR(200)')]
    property Nome: string read FNome write FNome;
    [TCampo('PRO_ESTADO', 'VARCHAR(8)')]
    property Estado: string read FEstado write FEstado;
    [TCampo('PRO_GTIN', 'VARCHAR(14)')]
    property Gtin: string read FGtin write FGtin;
    [TCampo('PRO_IAT', 'VARCHAR(1)')]
    property Iat: string read FIat write FIat;
    [TCampo('PRO_IPPT', 'VARCHAR(1)')]
    property Ippt: string read FIppt write FIppt;
    [TCampo('PRO_SIT_TRIB', 'VARCHAR(20)')]
    property Sit_trib: string read FSit_trib write FSit_trib;
    [TCampo('PRO_ALIQICMS_OPINT', 'SMALLINT')]
    property Aliqicms_opint: integer read FAliqicms_opint write FAliqicms_opint;
    [TCampo('PRO_PERC_RED_OPINT', 'NUMERIC(9,4)')]
    property Perc_red_opint: double read FPerc_red_opint write FPerc_red_opint;
    [TCampo('PRO_UM', 'SMALLINT')]
    property Um: integer read FUm write FUm;
    [TCampo('PRO_CST', 'VARCHAR(3)')]
    property Cst: string read FCst write FCst;
    [TCampo('PRO_GENERO', 'INTEGER')]
    property Genero: integer read FGenero write FGenero;
    [TCampo('PRO_TT', 'INTEGER')]
    property Tt: integer read FTt write FTt;
    [TCampo('PRO_NCM', 'VARCHAR(10)')]
    property Ncm: string read FNcm write FNcm;
    [TCampo('PRO_CFOP', 'VARCHAR(5)')]
    property Cfop: string read FCfop write FCfop;
    [TCampo('PRO_ESTOQUE', 'CHAR(1)')]
    property Estoque: string read FEstoque write FEstoque;
    [TCampo('PRO_CAMINHO', 'VARCHAR(10)')]
    property Caminho: string read FCaminho write FCaminho;
    // PRO_TIPO mantido como property para evitar Dynamic SQL Error SQL error code = -303 conversion error from string ""
    property Tipo: string read FTipo write FTipo;
    [TCampo('PRO_CEST', 'VARCHAR(10)')]
    property Cest: string read FCest write FCest;
    [TCampo('PRO_FCP', 'CHAR(1)')]
    property Fcp: string read FFcp write FFcp;
    [TCampo('PRO_EXCECAO_NCM', 'SMALLINT')]
    property Excecao_ncm: integer read FExcecao_ncm write FExcecao_ncm;
    [TCampo('PRO_TIPO_ITEM', 'VARCHAR(2)')]
    property Tipo_item: string read FTipo_item write FTipo_item;
    [TCampo('PRO_BALANCA', 'CHAR(1)')]
    property Balanca: string read FBalanca write FBalanca;
    [TCampo('PRO_DIAS_VALIDADE', 'SMALLINT')]
    property Dias_validade: integer read FDias_validade write FDias_validade;
    [TCampo('PRO_VALORV_PRAZO', 'NUMERIC(12,4)')]
    property Valorv_prazo: double read FValorv_prazo write FValorv_prazo;
    // PRO_VALIDADE mantido como property para evitar Dynamic SQL Error SQL error code = -303 conversion error from string ""
    property Validade: string read FValidade write FValidade;
    property Texto_semente_tratada: string read FTexto_semente_tratada write FTexto_semente_tratada;
    property Caminho_imagem: string read FCaminho_imagem write FCaminho_imagem;
    [TCampo('PRO_COMO_EH_VENDIDO', 'VARCHAR(10)')]
    property Como_eh_vendido: string read FComo_eh_vendido write FComo_eh_vendido;
    // PRO_COD_FISCAL, PRO_FISCAL_GERAR e PRO_EMITIR_NEGATIVO tratados via SQL seguro no controller
    property Pro_cod_fiscal: integer read FCod_fiscal write FCod_fiscal;
    property Pro_fiscal_gerar: string read FFiscal_gerar write FFiscal_gerar;
    property Pro_emitir_negativo: string read FEmitir_negativo write FEmitir_negativo;
    [TCampo('PRO_VALOR_DINHEIRO', 'NUMERIC(12,4)')]
    property Valor_dinheiro: double read FValor_dinheiro write FValor_dinheiro;
    [TCampo('PRO_VALORP', 'NUMERIC(12,4)')]
    property Valorp: double read FValorp write FValorp;
    [TCampo('PRO_GRUPO1', 'SMALLINT')]
    property Grupo1: integer read FGrupo1 write FGrupo1;
    [TCampo('PRO_MODELO', 'INTEGER')]
    property Modelo: integer read FModelo write FModelo;
    // PRO_COR removido para compatibilidade e prevencao de erro de conversao
    property Cor: string read FCor write FCor;
    [TCampo('PRO_MARCA', 'VARCHAR(30)')]
    property Marca: string read FMarca write FMarca;
    [TCampo('PRO_COLECAO', 'VARCHAR(30)')]
    property Colecao: string read FColecao write FColecao;
    [TCampo('PRO_REFERENCIA', 'VARCHAR(30)')]
    property Referencia: string read FReferencia write FReferencia;
    [TRelacionamento('TOTALIZADORES', 'TOT_CODIGO', 'PRO_TOTALIZADOR', TTotalizador, TTipoRelacionamento.UmPraUm)]
    property Totalizador: TTotalizador read FTotalizador write FTotalizador;
  end;

implementation

end.
