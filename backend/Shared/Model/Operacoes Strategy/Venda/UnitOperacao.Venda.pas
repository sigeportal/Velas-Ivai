unit UnitOperacao.Venda;

interface

uses
	UnitOperacoes.Strategy.Interfaces,
	System.Classes,
	System.Math,
	System.Generics.Collections,
	UnitObserver.Model.Interfaces,
	UnitPedFat.Model,
	UnitPF_Parcela.Model,
	UnitVendas.Model,
	UnitVenEst.Model,
	UnitFuncoesComuns,
	UnitFunctions,
	UnitConnection.Model.Interfaces,
	UnitFaturamento.Model,
	UnitTipoPgm.Model,
	UnitRecebimentos.Model,
	UnitCaixa.Model,
	UnitMovimentacoes.Model,
	UnitRecPgm.Model,
	UnitVeAdicionais.Model,
	UnitVeOpcoes.Model,
	FireDAC.Comp.Client;

type
	TOperacaoVenda = class(TInterfacedObject, iOperacoesStrategy)
	private
		FCOD_DAV           : integer;
		FListaPF_Parcela   : TList<TPF_Parcela>;
		FPed_Fat           : TPedFat;
		FTipoFatura        : TTipoFatura;
		FTipoDescontoCartao: TTipoDescontoCartao;
		FPercentualJuros   : Double;
		FVenda             : TVendas;
		FConnection        : TFDConnection;
		FTransaction       : TFDTransaction;
		ListaItens         : TList<TVenEst>;
		procedure AtualizaMovEstado(CodMov: integer);
		procedure GerarDAVFiscal;
		function CriarQuery: TFDQuery;
	public
		constructor Create;
		destructor Destroy; override;
		class function New: iOperacoesStrategy;
		function SetPF_Parcela(Value: TPF_Parcela): iOperacoesStrategy;
		function SetPed_Fat(Value: TPedFat): iOperacoesStrategy;
		function SetTipoFatura(Value: TTipoFatura): iOperacoesStrategy;
		function SetOperacao(Value: TObject): iOperacoesStrategy;
		function SetItens(Value: TObject): iOperacoesStrategy;
		function SetContextoTransacao(Connection: TFDConnection; Transaction: TFDTransaction): iOperacoesStrategy;
		function SetPercentualJuros(Value: Double): iOperacoesStrategy;
		function SetTipoDescontoCartao(Value: TTipoDescontoCartao): iOperacoesStrategy;
		function InsereOperacao: iOperacoesStrategy;
		function InsereItens: iOperacoesStrategy;
		function InserePedFat: iOperacoesStrategy;
		function InserePFParcela: iOperacoesStrategy;
		function InsereFaturamento: iOperacoesStrategy;
		function CodigoDAV: integer;
	end;

implementation

{ TOperacaoVenda }

uses
	System.SysUtils,	
	UnitInsereTabela.Model,
	UnitDatabase,
	UnitProdutos.Model,
	UnitHisPro.Model;

procedure TOperacaoVenda.AtualizaMovEstado(CodMov: integer);
var
	Query: TFDQuery;
begin
	Query := CriarQuery;
  try
    try
      Query.SQL.Add('UPDATE MOVIMENTACOES SET MOV_ESTADO = ''B'' WHERE MOV_CODIGO = :CODIGO');
      Query.ParamByName('CODIGO').AsInteger := CodMov;
      Query.ExecSQL;
    except
      on E: Exception do
      begin
        raise Exception.Create('Erro ao atualizar campo "MOV_ESTADO"!' + sLineBreak + E.Message);
      end;    
    end;
	finally
		Query.DisposeOf;
	end;
end;

function TOperacaoVenda.CodigoDAV: integer;
begin
	Result := FCOD_DAV;
end;

constructor TOperacaoVenda.Create;
begin
	/// ///
	FListaPF_Parcela    := TList<TPF_Parcela>.Create;
	ListaItens          := TList<TVenEst>.Create;
	FTipoDescontoCartao := TTipoDescontoCartao.Despesa;
	FTipoDescontoCartao := TTipoDescontoCartao.Despesa;
end;

function TOperacaoVenda.CriarQuery: TFDQuery;
begin
	Result := TFDQuery.Create(nil);
	Result.Connection := FConnection;
	Result.Transaction := FTransaction;
end;

destructor TOperacaoVenda.Destroy;
begin
	FListaPF_Parcela.DisposeOf;
	ListaItens.DisposeOf;
  FPed_Fat.DisposeOf;
  FVenda.DisposeOf;
	inherited;
end;

function TOperacaoVenda.InsereFaturamento: iOperacoesStrategy;
var
	Cod_Mov              : integer;
	Cod_Rec              : integer;
	Cod_LDRF             : integer;
	Parcela              : integer;
	i                    : integer;
	Vencimento           : TDateTime;
	ContaCreditar        : integer;
	ValorPago            : Currency;
	SubDespesa           : TSubDespesa;
	CondicaoPgtoAVista   : Boolean;
	EmitirNFCAposOperacao: Boolean;
	Notificacao          : TNotificacao;
	Faturamento          : TFaturamento;
	TipoPgm              : TTipoPgm;
	Recebimento          : TRecebimento;
	Caixa                : TCaixa;
	Movimentacao         : TMovimentacoes;
	RecPgm               : TRecPgm;
begin
	Result := Self;
	Faturamento := nil;
	try
		try
		// FATURAMENTO DE PEDIDO A PRAZO
		Faturamento           := TFaturamento.Create(FConnection, FTransaction);
		Faturamento.Codigo    := FPed_Fat.FAT;
		Faturamento.Cli       := FVenda.Cli;
		Faturamento.Valor     := FVenda.Valor;
		Faturamento.Parcelas  := FPed_Fat.Parcelas;
		Faturamento.Juros     := 0;
		Faturamento.TipoPgm   := integer(FTipoFatura);
		Faturamento.Tipo      := 1;
		Faturamento.Descricao := FVenda.Codigo;
		Faturamento.Data      := FPed_Fat.Data;
		Faturamento.SalvaNoBanco(1);
		Parcela := 1;
		for i   := 0 to Pred(FListaPF_Parcela.Count) do
		begin
			TipoPgm     := nil;
			Recebimento := nil;
			Caixa       := nil;
			RecPgm      := nil;
			try
			// tipo pgm
			TipoPgm := TTipoPgm.Create(FConnection, FTransaction);
			TipoPgm.BuscaDadosTabela(FListaPF_Parcela[i].TP);
			CondicaoPgtoAVista := (FListaPF_Parcela[i].TP = 0) or (TipoPgm.Condicao.ToUpper = 'V');
			/// insere recebimento
			Cod_Rec     := IncrementaGenerator('GEN_REC');
			Recebimento := TRecebimento.Create(FConnection, FTransaction);
			Recebimento.Codigo     := Cod_Rec;
			Recebimento.Valor      := FListaPF_Parcela[i].Valor;
			Recebimento.Vencimento := FListaPF_Parcela[i].Vencimento;
			if CondicaoPgtoAVista then
				Recebimento.Estado := 3
			else
				Recebimento.Estado  := 1;
			Recebimento.Duplicata := FPed_Fat.FAT.ToString + '-' + inttostr(Parcela) + '/' + FPed_Fat.Parcelas.ToString;
			if TipoPgm.Titulo = 'N' then
				Recebimento.Fpg := 1
			else
				Recebimento.Fpg     := 0;
			Recebimento.FAT       := FPed_Fat.FAT;
			Recebimento.Juros     := FListaPF_Parcela[i].Juros;
			Recebimento.Descontos := FListaPF_Parcela[i].Descontos;
			Caixa                 := TCaixa.Create(FConnection, FTransaction);
			Recebimento.Cai        := Caixa.Codigo;
			Recebimento.Tipo       := TipoPgm.Descricao;
			Recebimento.Con        := FListaPF_Parcela[i].TP;
			Recebimento.Datar      := FListaPF_Parcela[i].Vencimento;
			Recebimento.Situacao   := 0;
			Recebimento.Descontado := 'N';
			Recebimento.SalvaNoBanco(1);
			/// /
			if CondicaoPgtoAVista then
			begin
				if FTipoDescontoCartao = TTipoDescontoCartao.DescontoRecebimento then
					ValorPago := ifThen(FPercentualJuros > 0, Arredondar(FListaPF_Parcela[i].Valorpg * FPercentualJuros, 2), FListaPF_Parcela[i].Valorpg)
				else
					ValorPago  := FListaPF_Parcela[i].Valorpg;
				Cod_Mov      := IncrementaGenerator('GEN_MOV');
				Movimentacao := TMovimentacoes.Create(FConnection, FTransaction);
				Movimentacao.Codigo    := Cod_Mov;
				Movimentacao.Credito   := ValorPago;
				Movimentacao.Debito    := 0;
				Movimentacao.Descricao := String('VD - ' + FPed_Fat.Cliente).Substring(0, 30);
				Movimentacao.Tipo      := 1;
				Movimentacao.Data      := FPed_Fat.Data;
				Movimentacao.Con       := 0; // caixa
				Movimentacao.Datahora  := Now;
				Movimentacao.Plano     := '1.1';
				Movimentacao.Nome      := 'VENDA';
				Movimentacao.Cai       := Caixa.Codigo;
				Movimentacao.Troco     := 0;
				Movimentacao.PDV       := Caixa.PDV;
				Movimentacao.Executar;
				Movimentacao.DisposeOf;
				// se tem uma conta vinculada ao tipo pgm então faz a transferencia
				ContaCreditar := TipoPgm.Conta;
				if ContaCreditar > 0 then
				begin
					AtualizaMovEstado(Cod_Mov);
					// debita o caixa
					Cod_Mov                := IncrementaGenerator('GEN_MOV');
					Movimentacao           := TMovimentacoes.Create(FConnection, FTransaction);
					Movimentacao.Codigo    := Cod_Mov;
					Movimentacao.Credito   := 0;
					Movimentacao.Debito    := ValorPago;
					Movimentacao.Descricao := String('TR - ' + FPed_Fat.Cliente).Substring(0, 30);
					Movimentacao.Tipo      := 5;
					Movimentacao.Data      := FPed_Fat.Data;
					Movimentacao.Con       := 0; // caixa
					Movimentacao.Datahora  := Now;
					Movimentacao.Plano     := '5.4';
					Movimentacao.Nome      := 'TRANSFERENCIA';
					Movimentacao.Cai       := Caixa.Codigo;
					Movimentacao.Troco     := 0;
					Movimentacao.PDV       := Caixa.PDV;
					Movimentacao.Executar;
					Movimentacao.DisposeOf;
					AtualizaMovEstado(Cod_Mov);
					// credita a conta
					Cod_Mov                := IncrementaGenerator('GEN_MOV');
					Movimentacao           := TMovimentacoes.Create(FConnection, FTransaction);
					Movimentacao.Codigo    := Cod_Mov;
					Movimentacao.Credito   := ValorPago;
					Movimentacao.Debito    := 0;
					Movimentacao.Descricao := String('VD - ' + FPed_Fat.Cliente).Substring(0, 30);
					Movimentacao.Tipo      := 1;
					Movimentacao.Data      := FPed_Fat.Data;
					Movimentacao.Con       := ContaCreditar;
					Movimentacao.Datahora  := Now;
					Movimentacao.Plano     := '1.1';
					Movimentacao.Nome      := 'VENDA';
					Movimentacao.Cai       := Caixa.Codigo;
					Movimentacao.Troco     := 0;
					Movimentacao.PDV       := Caixa.PDV;
					Movimentacao.Executar;
					Movimentacao.DisposeOf;
				end;
				// altera o vencimento porque foi baixado no mesmo dia
				if CondicaoPgtoAVista then
					Vencimento := Date
				else
					Vencimento := FListaPF_Parcela[i].Vencimento;
				/// //
				RecPgm := TRecPgm.Create(FConnection, FTransaction);
				RecPgm.Codigo   := IncrementaGenerator('GEN_RR');
				RecPgm.Datapgm  := Vencimento;
				RecPgm.Dinheiro := ifThen(FPercentualJuros > 0, Arredondar(FListaPF_Parcela[i].Valorpg * FPercentualJuros, 2), FListaPF_Parcela[i].Valorpg);
				RecPgm.Cheque   := 0;
				RecPgm.Rec      := Cod_Rec;
				RecPgm.Hora     := Now;
				RecPgm.Fun      := FPed_Fat.Fun;
				RecPgm.Cai      := Caixa.Codigo;
				RecPgm.Mov      := Cod_Mov;
				RecPgm.SalvaNoBanco(1);
			end
			else
			begin
				RecPgm := TRecPgm.Create(FConnection, FTransaction);
				RecPgm.InsereRegistroPrazo(IncrementaGenerator('GEN_RR'), Cod_Rec);
			end;
			finally
				if Assigned(RecPgm) then
					RecPgm.DisposeOf;
				if Assigned(Caixa) then
					Caixa.DisposeOf;
				if Assigned(Recebimento) then
					Recebimento.DisposeOf;
				if Assigned(TipoPgm) then
					TipoPgm.DisposeOf;
			end;
			Parcela := Parcela + 1;
		end;
	except
		on E: Exception do
		begin
			raise Exception.Create('Erro ao inserir Faturamento Venda!' + sLineBreak + E.Message);
		end;
		end;
	finally
		if Assigned(Faturamento) then
			Faturamento.DisposeOf;
	end;
end;

function TOperacaoVenda.InsereItens: iOperacoesStrategy;
var
	Cod            : integer;
	Quantidadea    : Double;
	CodigoVenEst   : integer;
	VenEst         : TVenEst;
	i, c, o        : integer;
	Produto        : TProdutos;
	HisPro         : THisPro;
	Query          : TFDQuery;
	VenEstAux      : TVenEst;
	ComplementoaAux: TVeAdicionais;
	OpcoesAux      : TVeOpcoes;
	SomaComplementos: Currency;
	SomaOpcoes: Currency;
begin
	Result := Self;
	try
		for i := 0 to Pred(ListaItens.Count) do
		begin
			VenEst := ListaItens[i];
			// salva item
			CodigoVenEst  := IncrementaGenerator('GEN_VE');
			VenEst.Codigo := CodigoVenEst;
			VenEst.Ven    := FVenda.Codigo;
      SomaComplementos := 0;
			// insere os adicionais de complementos
			for c := Low(VenEst.Complementos) to High(VenEst.Complementos) do
			begin
				ComplementoaAux            := TVeAdicionais.Create(FConnection, FTransaction);
				try
					ComplementoaAux.Codigo     := IncrementaGenerator('GEN_VE_ADICIONAIS');
					ComplementoaAux.Ve         := CodigoVenEst;
					ComplementoaAux.Adi        := VenEst.Complementos[c].Adi;
					ComplementoaAux.Quantidade := VenEst.Complementos[c].Quantidade;
					ComplementoaAux.Valor      := VenEst.Complementos[c].Valor;
					ComplementoaAux.SalvaNoBanco(1);
					SomaComplementos := SomaComplementos + (VenEst.Complementos[c].Quantidade * VenEst.Complementos[c].Valor);
				finally
					ComplementoaAux.DisposeOf;
				end;
			end;
      SomaOpcoes := 0;
			// insere as opcoes
			for o := Low(VenEst.OpcoesNivel) to High(VenEst.OpcoesNivel) do
			begin
				OpcoesAux                := TVeOpcoes.Create(FConnection, FTransaction);
				try
					OpcoesAux.Codigo         := IncrementaGenerator('GEN_VE_OPCOES');
					OpcoesAux.Ve             := CodigoVenEst;
					OpcoesAux.CodNivel       := VenEst.OpcoesNivel[o].CodNivel;
					OpcoesAux.Quantidade     := VenEst.OpcoesNivel[o].Quantidade;
					OpcoesAux.ValorAdicional := VenEst.OpcoesNivel[o].ValorAdicional;
					OpcoesAux.SalvaNoBanco(1);
					SomaOpcoes := SomaOpcoes + (VenEst.OpcoesNivel[o].Quantidade * VenEst.OpcoesNivel[o].ValorAdicional);
				finally
					OpcoesAux.DisposeOf;
				end;
			end;
			// clona o venEst e salva no banco
			VenEstAux := TVenEst.Create(FConnection, FTransaction);
			try
				VenEstAux.Codigo          := VenEst.Codigo;
				VenEstAux.Valor           := VenEst.Valor;
				VenEstAux.Quantidade      := VenEst.Quantidade;
				VenEstAux.Ven             := VenEst.Ven;
				VenEstAux.Pro             := VenEst.Pro;
				VenEstAux.Lucro           := VenEst.Lucro;
				VenEstAux.Valorr          := VenEst.Valorr;
				VenEstAux.Valorl          := VenEst.Valorl;
				VenEstAux.Valorf          := VenEst.Valorf;
				VenEstAux.Diferenca       := VenEst.Diferenca;
				VenEstAux.Liquido         := VenEst.Liquido;
				VenEstAux.Valor2          := VenEst.Valor2;
				VenEstAux.Valorcm         := VenEst.Valorcm;
				VenEstAux.Aliquota        := VenEst.Aliquota;
				VenEstAux.Gtin            := VenEst.Gtin;
				VenEstAux.Embalagem       := VenEst.Embalagem;
				VenEstAux.Valorb          := VenEst.Valorb;
				VenEstAux.Desconto        := VenEst.Desconto;
				VenEstAux.Valorc          := VenEst.Valorc;
				VenEstAux.Obs             := VenEst.Obs;
				VenEstAux.Gra             := VenEst.Gra;
				VenEstAux.Semente_tratada := VenEst.Semente_tratada;
				VenEstAux.Valor_partida   := VenEst.Valor_partida;
				VenEstAux.Variacao        := VenEst.Variacao;
				VenEstAux.Usu             := VenEst.Usu;
      	if VenEstAux.Valor = 0 then        
	      	VenEstAux.Valor := SomaComplementos + SomaOpcoes;
				VenEstAux.SalvaNoBanco(1);
			finally
				VenEstAux.DisposeOf;
			end;
			// quantidade anterior
			Quantidadea := 0;
			Produto     := TProdutos.Create(FConnection, FTransaction);
			try
				Produto.BuscaDadosTabela(VenEst.Pro);
				Quantidadea          := Produto.Quantidade;
				Cod                  := IncrementaGenerator('GEN_HP');
				HisPro               := THisPro.Create(FConnection, FTransaction);
				try
					HisPro.Codigo        := Cod;
					HisPro.Data          := Date;
					HisPro.Pro           := VenEst.Pro;
					HisPro.Origem        := copy('VD - ' + FVenda.Nome_cliente, 1, 30);
					HisPro.Doc           := FVenda.Codigo.ToString;
					HisPro.Quantidade    := VenEst.Quantidade;
					HisPro.ValorC        := Arredondar(VenEst.ValorC / VenEst.Quantidade, 2);
					HisPro.ValorV        := Arredondar(VenEst.Valor / VenEst.Quantidade, 2);
					HisPro.ValorCM       := Arredondar(VenEst.ValorCM / VenEst.Quantidade, 2);
					HisPro.ValorOp       := Arredondar(VenEst.Valorl / VenEst.Quantidade, 2);
					HisPro.ValorM        := Arredondar(VenEst.Valorf / VenEst.Quantidade, 2);
					HisPro.Tipo          := 'S';
					HisPro.Tipo2         := 1;
					HisPro.QuantAnterior := Quantidadea;
					HisPro.SalvaNoBanco(1);
				finally
					HisPro.DisposeOf;
				end;
				// DA BAIXA NO ESTOQUE E VERIFICA SE O PRODUTO PODE RECEBER O AJUSTE
				if not Produto.Estoque.Contains('N') then
				begin
					Query := CriarQuery;
					try
						Query.SQL.Add('UPDATE PRODUTOS SET PRO_QUANTIDADE = COALESCE(PRO_QUANTIDADE, 0) - :QUANTIDADE');
						Query.SQL.Add('WHERE PRO_CODIGO = :PRODUTO ');
						Query.ParamByName('QUANTIDADE').AsFloat := VenEst.Quantidade;
						Query.ParamByName('PRODUTO').AsInteger := VenEst.Pro;
						Query.ExecSQL;
					finally
						Query.DisposeOf;
					end;
				end;
			finally
				Produto.DisposeOf;
			end;
		end;

		// Gera o DAV com itens na Base Fiscal (FISCAL.FDB) com vinculo de precos reais e fiscais
		GerarDAVFiscal;
	except
		on E: Exception do
		begin
			raise Exception.Create('Erro ao inserir Ven Est!' + sLineBreak + E.Message);
		end;
	end;
end;

procedure TOperacaoVenda.GerarDAVFiscal;
var
	QryGen: iQuery;
	QryRealPro: iQuery;
	QryFiscPro: iQuery;
	QryInsertDAV: iQuery;
	QryInsertDP: iQuery;
	i: Integer;
	VenEst: TVenEst;
	CodProReal: Integer;
	CodProFiscal: Integer;
	NomeProFiscal: string;
	PrecoUnitFiscal: Double;
	ValorFiscalItem: Double;
	SomaFiscalTotal: Double;
	SomaVendaTotal: Double;
	NovoCodDav: Integer;
	NovoCodDP: Integer;
	QtdItem: Double;
begin
	try
		SomaFiscalTotal := 0;
		SomaVendaTotal  := 0;

		// Obter novo codigo de DAV no banco fiscal
		NovoCodDav := 0;
		try
			QryGen := TDatabase.QueryFiscal;
			QryGen.Clear;
			QryGen.Add('SELECT GEN_ID(GEN_DAV, 1) AS NOVO_COD FROM RDB$DATABASE');
			QryGen.Open;
			if not QryGen.DataSet.IsEmpty then
				NovoCodDav := QryGen.DataSet.FieldByName('NOVO_COD').AsInteger;
		except
			NovoCodDav := 0;
		end;

		if NovoCodDav <= 0 then
		begin
			try
				QryGen := TDatabase.QueryFiscal;
				QryGen.Clear;
				QryGen.Add('SELECT COALESCE(MAX(DAV_CODIGO), 0) + 1 AS NOVO_COD FROM DAV');
				QryGen.Open;
				if not QryGen.DataSet.IsEmpty then
					NovoCodDav := QryGen.DataSet.FieldByName('NOVO_COD').AsInteger;
			except
				NovoCodDav := 1;
			end;
		end;

		FCOD_DAV := NovoCodDav;

		// Inserir itens do DAV no banco fiscal
		for i := 0 to Pred(ListaItens.Count) do
		begin
			VenEst       := ListaItens[i];
			CodProReal   := VenEst.Pro;
			CodProFiscal := CodProReal;
			NomeProFiscal := '';
			PrecoUnitFiscal := 0;
			QtdItem      := VenEst.Quantidade;
			if QtdItem <= 0 then
				QtdItem := 1;

			// 1. Buscar vínculo no banco real
			try
				QryRealPro := TDatabase.Query;
				QryRealPro.Clear;
				QryRealPro.Add('SELECT PRO_COD_FISCAL, PRO_NOME, PRO_VALORV FROM PRODUTOS WHERE PRO_CODIGO = :COD');
				QryRealPro.AddParam('COD', CodProReal);
				QryRealPro.Open;
				if not QryRealPro.DataSet.IsEmpty then
				begin
					if QryRealPro.DataSet.FieldByName('PRO_COD_FISCAL').AsInteger > 0 then
						CodProFiscal := QryRealPro.DataSet.FieldByName('PRO_COD_FISCAL').AsInteger;
					NomeProFiscal := QryRealPro.DataSet.FieldByName('PRO_NOME').AsString;
					PrecoUnitFiscal := QryRealPro.DataSet.FieldByName('PRO_VALORV').AsFloat;
				end;
			except
			end;

			// 2. Buscar dados do produto fiscal no banco fiscal
			try
				QryFiscPro := TDatabase.QueryFiscal;
				QryFiscPro.Clear;
				QryFiscPro.Add('SELECT PRO_CODIGO, PRO_NOME, PRO_VALORV, PRO_VALOR_PAUTA, PRO_VALORC FROM PRODUTOS WHERE PRO_CODIGO = :COD');
				QryFiscPro.AddParam('COD', CodProFiscal);
				QryFiscPro.Open;
				if not QryFiscPro.DataSet.IsEmpty then
				begin
					NomeProFiscal := QryFiscPro.DataSet.FieldByName('PRO_NOME').AsString;
					if QryFiscPro.DataSet.FieldByName('PRO_VALOR_PAUTA').AsFloat > 0 then
						PrecoUnitFiscal := QryFiscPro.DataSet.FieldByName('PRO_VALOR_PAUTA').AsFloat
					else if QryFiscPro.DataSet.FieldByName('PRO_VALORV').AsFloat > 0 then
						PrecoUnitFiscal := QryFiscPro.DataSet.FieldByName('PRO_VALORV').AsFloat
					else if QryFiscPro.DataSet.FieldByName('PRO_VALORC').AsFloat > 0 then
						PrecoUnitFiscal := QryFiscPro.DataSet.FieldByName('PRO_VALORC').AsFloat;
				end;
			except
			end;

			if PrecoUnitFiscal <= 0 then
				PrecoUnitFiscal := (VenEst.Valor / QtdItem);

			ValorFiscalItem := PrecoUnitFiscal * VenEst.Quantidade;
			SomaFiscalTotal := SomaFiscalTotal + ValorFiscalItem;
			SomaVendaTotal  := SomaVendaTotal + VenEst.Valor;

			// Obter novo codigo de DP no banco fiscal
			NovoCodDP := 0;
			try
				QryGen := TDatabase.QueryFiscal;
				QryGen.Clear;
				QryGen.Add('SELECT GEN_ID(GEN_DP, 1) AS NOVO_COD FROM RDB$DATABASE');
				QryGen.Open;
				if not QryGen.DataSet.IsEmpty then
					NovoCodDP := QryGen.DataSet.FieldByName('NOVO_COD').AsInteger;
			except
				NovoCodDP := 0;
			end;

			if NovoCodDP <= 0 then
			begin
				try
					QryGen := TDatabase.QueryFiscal;
					QryGen.Clear;
					QryGen.Add('SELECT COALESCE(MAX(DP_CODIGO), 0) + 1 AS NOVO_COD FROM DAV_PRO');
					QryGen.Open;
					if not QryGen.DataSet.IsEmpty then
						NovoCodDP := QryGen.DataSet.FieldByName('NOVO_COD').AsInteger;
				except
					NovoCodDP := i + 1;
				end;
			end;

			// Inserir DAV_PRO no banco fiscal
			try
				QryInsertDP := TDatabase.QueryFiscal;
				QryInsertDP.Clear;
				QryInsertDP.Add('INSERT INTO DAV_PRO (DP_CODIGO, DP_DAV, DP_PRO, DP_NOME, DP_QUANTIDADE,');
				QryInsertDP.Add('DP_VALOR, DP_VALOR_FISCAL, DP_VALOR_VENDA, DP_VALORR, DP_VALORL, DP_VALORF,');
				QryInsertDP.Add('DP_LUCRO, DP_ALIQICMS, DP_GTIN, DP_EMBALAGEM, DP_CANCELADO, DP_DATA, DP_NITEM, DP_VE)');
				QryInsertDP.Add('VALUES (:CODIGO, :DAV, :PRO, :NOME, :QUANTIDADE,');
				QryInsertDP.Add(':VALOR, :VALOR_FISCAL, :VALOR_VENDA, :VALORR, :VALORL, :VALORF,');
				QryInsertDP.Add(':LUCRO, :ALIQICMS, :GTIN, :EMBALAGEM, :CANCELADO, :DATA, :NITEM, :VE)');
				QryInsertDP.AddParam('CODIGO', NovoCodDP);
				QryInsertDP.AddParam('DAV', FCOD_DAV);
				QryInsertDP.AddParam('PRO', CodProFiscal);
				QryInsertDP.AddParam('NOME', Copy(NomeProFiscal, 1, 100));
				QryInsertDP.AddParam('QUANTIDADE', VenEst.Quantidade);
				QryInsertDP.AddParam('VALOR', VenEst.Valor);
				QryInsertDP.AddParam('VALOR_FISCAL', ValorFiscalItem);
				QryInsertDP.AddParam('VALOR_VENDA', VenEst.Valor);
				QryInsertDP.AddParam('VALORR', VenEst.Valorr);
				QryInsertDP.AddParam('VALORL', VenEst.Valorl);
				QryInsertDP.AddParam('VALORF', VenEst.Valorf);
				QryInsertDP.AddParam('LUCRO', VenEst.Lucro);
				QryInsertDP.AddParam('ALIQICMS', VenEst.Aliquota.ToString);
				QryInsertDP.AddParam('GTIN', Copy(VenEst.Gtin, 1, 14));
				QryInsertDP.AddParam('EMBALAGEM', Copy(VenEst.Embalagem, 1, 10));
				QryInsertDP.AddParam('CANCELADO', 'N');
				QryInsertDP.AddParam('DATA', Date);
				QryInsertDP.AddParam('NITEM', i + 1);
				QryInsertDP.AddParam('VE', VenEst.Codigo);
				QryInsertDP.ExecSQL;
			except
				on E: Exception do
					Writeln('Erro ao inserir DP Fiscal: ' + E.Message);
			end;
		end;

		// Inserir DAV no banco fiscal
		try
			QryInsertDAV := TDatabase.QueryFiscal;
			QryInsertDAV.Clear;
			QryInsertDAV.Add('INSERT INTO DAV (DAV_CODIGO, DAV_DATA, DAV_HORA, DAV_FUN, DAV_VALOR,');
			QryInsertDAV.Add('DAV_VALOR_FISCAL, DAV_VALOR_VENDA, DAV_TIPO_VALOR_VENDA, DAV_TIPO_EMISSAO,');
			QryInsertDAV.Add('DAV_CLI, DAV_CLIENTE, DAV_CPF_CNPJ, DAV_VENDA, DAV_FATURA, DAV_ESTADO,');
			QryInsertDAV.Add('DAV_FUNCAO, DAV_VALIDADE, DAV_FORMAS_PGM, DAV_NOVO)');
			QryInsertDAV.Add('VALUES (:CODIGO, :DATA, :HORA, :FUN, :VALOR,');
			QryInsertDAV.Add(':VALOR_FISCAL, :VALOR_VENDA, :TIPO_VALOR_VENDA, :TIPO_EMISSAO,');
			QryInsertDAV.Add(':CLI, :CLIENTE, :CPF_CNPJ, :VENDA, :FATURA, :ESTADO,');
			QryInsertDAV.Add(':FUNCAO, :VALIDADE, :FORMAS_PGM, :NOVO)');
			QryInsertDAV.AddParam('CODIGO', FCOD_DAV);
			QryInsertDAV.AddParam('DATA', Date);
			QryInsertDAV.AddParam('HORA', Now);
			QryInsertDAV.AddParam('FUN', 1);
			QryInsertDAV.AddParam('VALOR', FVenda.Valor);
			QryInsertDAV.AddParam('VALOR_FISCAL', SomaFiscalTotal);
			QryInsertDAV.AddParam('VALOR_VENDA', FVenda.Valor);
			QryInsertDAV.AddParam('TIPO_VALOR_VENDA', 'REAL');
			QryInsertDAV.AddParam('TIPO_EMISSAO', 'CHEIA');
			QryInsertDAV.AddParam('CLI', FVenda.Cli);
			QryInsertDAV.AddParam('CLIENTE', Copy(FVenda.Nome_cliente, 1, 50));
			QryInsertDAV.AddParam('CPF_CNPJ', '000.000.000-00');
			QryInsertDAV.AddParam('VENDA', FVenda.Codigo);
			QryInsertDAV.AddParam('FATURA', FPed_Fat.FAT);
			QryInsertDAV.AddParam('ESTADO', 2);
			QryInsertDAV.AddParam('FUNCAO', 'ORCAMENTO');
			QryInsertDAV.AddParam('VALIDADE', '10 DIAS');
			QryInsertDAV.AddParam('FORMAS_PGM', 'DINHEIRO');
			QryInsertDAV.AddParam('NOVO', 0);
			QryInsertDAV.ExecSQL;
		except
			on E: Exception do
				Writeln('Erro ao inserir DAV Fiscal: ' + E.Message);
		end;
	except
		on E: Exception do
			Writeln('Erro ao gerar DAV Fiscal: ' + E.Message);
	end;
end;

function TOperacaoVenda.InsereOperacao: iOperacoesStrategy;
begin
	Result       := Self;
	FPed_Fat.FAT := IncrementaGenerator('GEN_FAT');
	try
		if FVenda.Codigo = 0 then
			FVenda.Codigo    := GeraCodigo('VENDAS', 'VEN_CODIGO');
		FVenda.Datac       := StrToDate('01/01/1900');
		FVenda.DAV         := 2;
		FVenda.Data        := Date;
		FVenda.Hora        := Now;
		FVenda.DEVOLUCAO_P := 'N';
		FVenda.FAT         := FPed_Fat.FAT;
		FVenda.SalvaNoBanco(1);
	except
		on E: Exception do
		begin
			raise Exception.Create('Erro ao inserir Venda!' + sLineBreak + E.Message);
		end;
	end;
end;

function TOperacaoVenda.InserePedFat: iOperacoesStrategy;
var
	i          : integer;
	SomaVlrPago: Currency;
	Ped_FatAux : TPedFat;
begin
	Result := Self;
	try
		SomaVlrPago      := 0;
		for i            := 0 to Pred(FListaPF_Parcela.Count) do
			SomaVlrPago    := SomaVlrPago + FListaPF_Parcela[i].Valorpg;
		FPed_Fat.Valorpg := SomaVlrPago;
		FPed_Fat.Cod_Ped := FVenda.Codigo;
		FPed_Fat.Codigo  := IncrementaGenerator('GEN_PF');
		Ped_FatAux       := TPedFat.Create(FConnection, FTransaction);
		try
			Ped_FatAux.Codigo      := FPed_Fat.Codigo;
			Ped_FatAux.Ficha       := FPed_Fat.Ficha;
			Ped_FatAux.Cod_Ped     := FPed_Fat.Cod_Ped;
			Ped_FatAux.Desconto    := FPed_Fat.Desconto;
			Ped_FatAux.Valor       := FPed_Fat.Valor;
			Ped_FatAux.DataC       := FPed_Fat.DataC;
			Ped_FatAux.ValorPG     := FPed_Fat.ValorPG;
			Ped_FatAux.Cliente     := FPed_Fat.Cliente;
			Ped_FatAux.Tabela      := FPed_Fat.Tabela;
			Ped_FatAux.ValorB      := FPed_Fat.ValorB;
			Ped_FatAux.FUN         := FPed_Fat.FUN;
			Ped_FatAux.Campo_DataC := FPed_Fat.Campo_DataC;
			Ped_FatAux.FAT         := FPed_Fat.FAT;
			Ped_FatAux.Parcelas    := FPed_Fat.Parcelas;
			Ped_FatAux.Campo_Fat   := FPed_Fat.Campo_Fat;
			Ped_FatAux.Tipo        := FPed_Fat.Tipo;
			Ped_FatAux.Cod_Cli     := FPed_Fat.Cod_Cli;
			Ped_FatAux.Campo_Ped   := FPed_Fat.Campo_Ped;
			Ped_FatAux.Data        := FPed_Fat.Data;
			Ped_FatAux.SalvaNoBanco(1);
		finally
			Ped_FatAux.DisposeOf;
		end;
	except
		on E: Exception do
		begin
			raise Exception.Create('Erro ao inserir Ped Fat!' + sLineBreak + E.Message);
		end;
	end;
end;

function TOperacaoVenda.InserePFParcela: iOperacoesStrategy;
var
	Parcela     : integer;
	i           : integer;
	PFParcelaAux: TPF_Parcela;
begin
	Result := Self;
	try
		Parcela := 1;
		for i   := 0 to Pred(FListaPF_Parcela.Count) do
		begin
			PFParcelaAux := TPF_Parcela.Create(FConnection, FTransaction);
			try
				PFParcelaAux.TP         := FListaPF_Parcela[i].TP;
				PFParcelaAux.Valor      := FListaPF_Parcela[i].Valor;
				PFParcelaAux.Vencimento := FListaPF_Parcela[i].Vencimento;
				PFParcelaAux.Juros      := FListaPF_Parcela[i].Juros;
				PFParcelaAux.Descontos  := FListaPF_Parcela[i].Descontos;
				PFParcelaAux.Valorpg    := FListaPF_Parcela[i].Valorpg;
				PFParcelaAux.Codigo     := IncrementaGenerator('GEN_PFP');
				PFParcelaAux.PF         := FPed_Fat.Codigo;
				PFParcelaAux.Estado     := 2; // Faturado
				PFParcelaAux.Duplicata  := FPed_Fat.FAT.ToString + '-' + inttostr(Parcela) + '/' + FPed_Fat.Parcelas.ToString;
				PFParcelaAux.SalvaNoBanco(1);
			finally
				PFParcelaAux.DisposeOf;
			end;
			Inc(Parcela);
		end;
	except
		on E: Exception do
		begin
			raise Exception.Create('Erro ao inserir PF Parcela!' + sLineBreak + E.Message);
		end;
	end;
end;

class function TOperacaoVenda.New: iOperacoesStrategy;
begin
	Result := Self.Create;
end;

function TOperacaoVenda.SetItens(Value: TObject): iOperacoesStrategy;
begin
	Result := Self;
	ListaItens.Add(TVenEst(Value));
end;

function TOperacaoVenda.SetContextoTransacao(Connection: TFDConnection; Transaction: TFDTransaction): iOperacoesStrategy;
begin
	Result := Self;
	FConnection := Connection;
	FTransaction := Transaction;
end;

function TOperacaoVenda.SetOperacao(Value: TObject): iOperacoesStrategy;
begin
	Result := Self;
	FVenda := TVendas(Value);
end;

function TOperacaoVenda.SetPed_Fat(Value: TPedFat): iOperacoesStrategy;
begin
	Result   := Self;
	FPed_Fat := Value;
end;

function TOperacaoVenda.SetPercentualJuros(Value: Double): iOperacoesStrategy;
begin
	Result           := Self;
	FPercentualJuros := Value;
end;

function TOperacaoVenda.SetPF_Parcela(Value: TPF_Parcela): iOperacoesStrategy;
begin
	Result := Self;
	FListaPF_Parcela.Add(Value);
end;

function TOperacaoVenda.SetTipoDescontoCartao(Value: TTipoDescontoCartao): iOperacoesStrategy;
begin
	Result              := Self;
	FTipoDescontoCartao := Value;
end;

function TOperacaoVenda.SetTipoFatura(Value: TTipoFatura): iOperacoesStrategy;
begin
	Result      := Self;
	FTipoFatura := Value;
end;

end.
