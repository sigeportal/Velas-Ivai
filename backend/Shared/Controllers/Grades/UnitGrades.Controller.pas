unit UnitGrades.Controller;

interface

uses
	Horse,
	Horse.Commons,
	Classes,
	SysUtils,
	System.Json;

type
	TGradesController = class
		class procedure Router;
		class procedure Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
		class procedure GetForID(Req: THorseRequest; Res: THorseResponse; Next: TProc);
		class procedure GetGradeProduto(Req: THorseRequest; Res: THorseResponse);
		class procedure GetPorCodbarra(Req: THorseRequest; Res: THorseResponse; Next: TProc);
		class procedure Post(Req: THorseRequest; Res: THorseResponse; Next: TProc);
		class procedure PostEmLote(Req: THorseRequest; Res: THorseResponse);
		class procedure Put(Req: THorseRequest; Res: THorseResponse; Next: TProc);
		class procedure Delete(Req: THorseRequest; Res: THorseResponse; Next: TProc);
	end;

implementation

{ TGradesController }

uses
	UnitConnection.Model.Interfaces,
	UnitDatabase,
	UnitFunctions,
	UnitGrades.Model,
	UnitTabela.Helpers, FireDAC.Comp.Client;

class procedure TGradesController.Delete(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
	Grades: TGrades;
	id    : Integer;
begin
	try
		id     := Req.Params.Items['id'].ToInteger();
		Grades := TGrades.Create(TDatabase.Connection);
		Grades.Apagar(id);
		Res.Send('').Status(THTTPStatus.NoContent);
	finally
		Grades.DisposeOf;
	end;
end;

class procedure TGradesController.Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
	Grades: TGrades;
	aJson : TJSONArray;
	Query : iQuery;
begin
	aJson := TJSONArray.Create;
	Query := TDatabase.Query;
	try
		Grades := TGrades.Create(TDatabase.Connection);
		try
			Grades.BuscaDadosTabela(GeraCodigo('GRADES', 'GRA_CODIGO') - 1);
		except
			Grades.BuscaDadosTabela(1);
		end;
		Query.Open('SELECT GRA_CODIGO FROM GRADES ORDER BY GRA_CODIGO');
		Query.Dataset.First;
		while not Query.Dataset.Eof do
		begin
			Grades.BuscaDadosTabela(Query.Dataset.FieldByName('GRA_CODIGO').AsInteger);
			aJson.Add(TJSONObject.ParseJSONValue(Grades.ToJson) as TJSONObject);
			Query.Dataset.Next;
		end;
		Res.Send<TJSONArray>(aJson);
	finally
		Grades.DisposeOf;
	end;
end;

class procedure TGradesController.GetForID(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
	Grades: TGrades;
	aJson : TJSONArray;
	id    : Integer;
begin
	aJson := TJSONArray.Create;
	id    := Req.Params.Items['id'].ToInteger();
	try
		Grades := TGrades.Create(TDatabase.Connection);
		Grades.BuscaDadosTabela(id);
		Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Grades.ToJson) as TJSONObject);
	finally
		Grades.DisposeOf;
	end;
end;

class procedure TGradesController.GetGradeProduto(Req: THorseRequest; Res: THorseResponse);
var
	aJson     : TJSONArray;
	Query     : iQuery;
	CodProduto: Integer;
	LItemObj  : TJSONObject;
begin
	aJson := TJSONArray.Create;
	if not Req.Params.ContainsKey('id') then
		raise Exception.Create('Campo id eh obrigatorio');
	CodProduto := Req.Params.Items['id'].ToInteger();
	Query      := TDatabase.Query;
	try
		Query.Clear;
		Query.Add('SELECT ');
		Query.Add('  G.GRA_CODIGO, G.GRA_PRO, G.GRA_TAM, G.GRA_VALOR, G.GRA_VALOR_DINHEIRO, G.GRA_VALOR_PRAZO, ');
		Query.Add('  G.GRA_QUANTIDADE, G.GRA_CODBARRA, G.GRA_COR, ');
		Query.Add('  T.TAM_TAMANHO, T.TAM_SIGLA ');
		Query.Add('FROM GRADES G ');
		Query.Add('LEFT JOIN TAMANHOS T ON (T.TAM_CODIGO = G.GRA_TAM) ');
		Query.Add('WHERE G.GRA_PRO = :PRODUTO ');
		Query.Add('ORDER BY G.GRA_CODIGO');
		Query.AddParam('PRODUTO', CodProduto);
		Query.Open();
		Query.Dataset.First;
		while not Query.Dataset.Eof do
		begin
			LItemObj := TJSONObject.Create;
			LItemObj.AddPair('codigo', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_CODIGO').AsInteger));
			LItemObj.AddPair('GRA_CODIGO', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_CODIGO').AsInteger));
			LItemObj.AddPair('pro', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_PRO').AsInteger));
			LItemObj.AddPair('GRA_PRO', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_PRO').AsInteger));
			LItemObj.AddPair('tam', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_TAM').AsInteger));
			LItemObj.AddPair('TAM_CODIGO', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_TAM').AsInteger));
			LItemObj.AddPair('tamanho', Query.Dataset.FieldByName('TAM_TAMANHO').AsString);
			LItemObj.AddPair('TAM_TAMANHO', Query.Dataset.FieldByName('TAM_TAMANHO').AsString);
			LItemObj.AddPair('sigla', Query.Dataset.FieldByName('TAM_SIGLA').AsString);
			LItemObj.AddPair('TAM_SIGLA', Query.Dataset.FieldByName('TAM_SIGLA').AsString);
			LItemObj.AddPair('valor', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR').AsFloat));
			LItemObj.AddPair('valor_dinheiro', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR_DINHEIRO').AsFloat));
			LItemObj.AddPair('valor_prazo', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR_PRAZO').AsFloat));
			LItemObj.AddPair('quantidade', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_QUANTIDADE').AsFloat));
			LItemObj.AddPair('GRA_QUANTIDADE', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_QUANTIDADE').AsFloat));
			LItemObj.AddPair('codbarra', Query.Dataset.FieldByName('GRA_CODBARRA').AsString);
			LItemObj.AddPair('GRA_CODBARRA', Query.Dataset.FieldByName('GRA_CODBARRA').AsString);
			LItemObj.AddPair('cor', Query.Dataset.FieldByName('GRA_COR').AsString);
			LItemObj.AddPair('GRA_COR', Query.Dataset.FieldByName('GRA_COR').AsString);
			aJson.Add(LItemObj);
			Query.Dataset.Next;
		end;
		Res.Send<TJSONArray>(aJson);
	finally
	end;
end;

function GerarEan13Grade(const ACodigoGrade, AProCodigo, ATamCodigo: Integer): string;
var
	Base12: string;
	OddSum, EvenSum, Total, CheckDigit, I: Integer;
begin
	if ACodigoGrade > 0 then
		Base12 := '789' + Format('%.9d', [ACodigoGrade])
	else if (AProCodigo > 0) and (ATamCodigo > 0) then
		Base12 := '789' + Format('%.6d', [AProCodigo]) + Format('%.3d', [ATamCodigo])
	else
		Base12 := '789' + Format('%.9d', [AProCodigo]);

	if Length(Base12) > 12 then
		Base12 := Copy(Base12, 1, 12);

	OddSum := 0;
	EvenSum := 0;
	for I := 1 to 12 do
	begin
		if (I mod 2) <> 0 then
			OddSum := OddSum + StrToIntDef(Base12[I], 0)
		else
			EvenSum := EvenSum + StrToIntDef(Base12[I], 0);
	end;
	Total := OddSum + (EvenSum * 3);
	CheckDigit := (10 - (Total mod 10)) mod 10;
	Result := Base12 + IntToStr(CheckDigit);
end;

class procedure TGradesController.GetPorCodbarra(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
	CodBarra: string;
	Query: iQuery;
	LResObj, LGradeObj, LProdObj: TJSONObject;
begin
	if not Req.Params.ContainsKey('codbarra') then
	begin
		Res.Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'Codigo de barras nao informado')).Status(THTTPStatus.BadRequest);
		Exit;
	end;

	CodBarra := Trim(Req.Params.Items['codbarra']);
	Query := TDatabase.Query;
	try
		Query.Clear;
		Query.Add('SELECT FIRST 1 ');
		Query.Add('  G.GRA_CODIGO, G.GRA_PRO, G.GRA_TAM, G.GRA_VALOR, G.GRA_VALOR_DINHEIRO, G.GRA_VALOR_PRAZO, ');
		Query.Add('  G.GRA_QUANTIDADE, G.GRA_CODBARRA, G.GRA_COR, ');
		Query.Add('  T.TAM_TAMANHO, T.TAM_SIGLA, ');
		Query.Add('  P.PRO_CODIGO, P.PRO_NOME, P.PRO_DESCRICAO, P.PRO_VALORV, P.PRO_VALORC, P.PRO_VALORV_PRAZO, ');
		Query.Add('  P.PRO_VALOR_DINHEIRO, P.PRO_GRU, P.PRO_FOR, P.PRO_CODBARRA, P.PRO_CFOP, P.PRO_COD_FISCAL, ');
		Query.Add('  P.PRO_FISCAL_GERAR, P.PRO_EMITIR_NEGATIVO, ');
		Query.Add('  G1.G1_CODIGO, G1.G1_NOME ');
		Query.Add('FROM GRADES G ');
		Query.Add('JOIN PRODUTOS P ON (P.PRO_CODIGO = G.GRA_PRO) ');
		Query.Add('LEFT JOIN TAMANHOS T ON (T.TAM_CODIGO = G.GRA_TAM) ');
		Query.Add('LEFT JOIN GRUPOS GR ON (GR.GRU_CODIGO = P.PRO_GRU) ');
		Query.Add('LEFT JOIN GRUPO_1 G1 ON (G1.G1_CODIGO = GR.GRU_G1) ');
		Query.Add('WHERE G.GRA_CODBARRA = :CODBARRA');
		Query.AddParam('CODBARRA', CodBarra);
		Query.Open;

		if not Query.Dataset.Eof then
		begin
			LGradeObj := TJSONObject.Create;
			LGradeObj.AddPair('codigo', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_CODIGO').AsInteger));
			LGradeObj.AddPair('pro', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_PRO').AsInteger));
			LGradeObj.AddPair('tam', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_TAM').AsInteger));
			LGradeObj.AddPair('tamanho', Query.Dataset.FieldByName('TAM_TAMANHO').AsString);
			LGradeObj.AddPair('sigla', Query.Dataset.FieldByName('TAM_SIGLA').AsString);
			LGradeObj.AddPair('valor', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR').AsFloat));
			LGradeObj.AddPair('valor_dinheiro', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR_DINHEIRO').AsFloat));
			LGradeObj.AddPair('valor_prazo', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR_PRAZO').AsFloat));
			LGradeObj.AddPair('quantidade', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_QUANTIDADE').AsFloat));
			LGradeObj.AddPair('codbarra', Query.Dataset.FieldByName('GRA_CODBARRA').AsString);
			LGradeObj.AddPair('cor', Query.Dataset.FieldByName('GRA_COR').AsString);

			LProdObj := TJSONObject.Create;
			LProdObj.AddPair('codigo', TJSONNumber.Create(Query.Dataset.FieldByName('PRO_CODIGO').AsInteger));
			LProdObj.AddPair('nome', Query.Dataset.FieldByName('PRO_NOME').AsString);
			LProdObj.AddPair('descricao', Query.Dataset.FieldByName('PRO_DESCRICAO').AsString);
			LProdObj.AddPair('valor', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR').AsFloat));
			LProdObj.AddPair('valorv', TJSONNumber.Create(Query.Dataset.FieldByName('PRO_VALORV').AsFloat));
			LProdObj.AddPair('valorc', TJSONNumber.Create(Query.Dataset.FieldByName('PRO_VALORC').AsFloat));
			LProdObj.AddPair('valorv_prazo', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR_PRAZO').AsFloat));
			LProdObj.AddPair('valor_dinheiro', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_VALOR_DINHEIRO').AsFloat));
			LProdObj.AddPair('categoria', TJSONNumber.Create(Query.Dataset.FieldByName('PRO_GRU').AsInteger));
			LProdObj.AddPair('grupo', TJSONNumber.Create(Query.Dataset.FieldByName('G1_CODIGO').AsInteger));
			LProdObj.AddPair('g1_nome', Query.Dataset.FieldByName('G1_NOME').AsString);
			LProdObj.AddPair('grade', TJSONNumber.Create(Query.Dataset.FieldByName('GRA_CODIGO').AsInteger));
			LProdObj.AddPair('codbarra', Query.Dataset.FieldByName('GRA_CODBARRA').AsString);
			LProdObj.AddPair('pro_cfop', Query.Dataset.FieldByName('PRO_CFOP').AsString);
			LProdObj.AddPair('pro_cod_fiscal', TJSONNumber.Create(Query.Dataset.FieldByName('PRO_COD_FISCAL').AsInteger));
			LProdObj.AddPair('pro_fiscal_gerar', Query.Dataset.FieldByName('PRO_FISCAL_GERAR').AsString);
			LProdObj.AddPair('pro_emitir_negativo', Query.Dataset.FieldByName('PRO_EMITIR_NEGATIVO').AsString);

			LResObj := TJSONObject.Create;
			LResObj.AddPair('sucesso', TJSONBool.Create(True));
			LResObj.AddPair('grade', LGradeObj);
			LResObj.AddPair('produto', LProdObj);

			Res.Send<TJSONObject>(LResObj);
		end
		else
		begin
			Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Grade nao encontrada para o codigo de barras')).Status(THTTPStatus.NotFound);
		end;
	finally
	end;
end;

class procedure TGradesController.Post(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
	LBodyObj: TJSONObject;
	Query: iQuery;
	Cod, Pro, Tam, ExistCod: Integer;
	Valor, ValDinheiro, ValPrazo, Qtd: Double;
	CodBarra, Cor, ValStr: string;
begin
	try
		LBodyObj := Req.Body<TJSONObject>;
		if not Assigned(LBodyObj) then
		begin
			Res.Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'Payload JSON invalido')).Status(THTTPStatus.BadRequest);
			Exit;
		end;

		Pro := 0;
		if LBodyObj.GetValue('pro') <> nil then
			Pro := StrToIntDef(LBodyObj.GetValue('pro').Value, 0)
		else if LBodyObj.GetValue('gra_pro') <> nil then
			Pro := StrToIntDef(LBodyObj.GetValue('gra_pro').Value, 0);

		Tam := 0;
		if LBodyObj.GetValue('tam') <> nil then
			Tam := StrToIntDef(LBodyObj.GetValue('tam').Value, 0)
		else if LBodyObj.GetValue('gra_tam') <> nil then
			Tam := StrToIntDef(LBodyObj.GetValue('gra_tam').Value, 0);

		Valor := 0.0;
		if LBodyObj.GetValue('valor') <> nil then
		begin
			ValStr := LBodyObj.GetValue('valor').Value;
			Valor := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
		end;

		ValDinheiro := Valor;
		if LBodyObj.GetValue('valor_dinheiro') <> nil then
		begin
			ValStr := LBodyObj.GetValue('valor_dinheiro').Value;
			ValDinheiro := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
		end
		else if LBodyObj.GetValue('valordinheiro') <> nil then
		begin
			ValStr := LBodyObj.GetValue('valordinheiro').Value;
			ValDinheiro := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
		end;

		ValPrazo := Valor;
		if LBodyObj.GetValue('valor_prazo') <> nil then
		begin
			ValStr := LBodyObj.GetValue('valor_prazo').Value;
			ValPrazo := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
		end
		else if LBodyObj.GetValue('valorprazo') <> nil then
		begin
			ValStr := LBodyObj.GetValue('valorprazo').Value;
			ValPrazo := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
		end;

		Qtd := 1.0;
		if LBodyObj.GetValue('quantidade') <> nil then
		begin
			ValStr := LBodyObj.GetValue('quantidade').Value;
			Qtd := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 1.0);
		end
		else if LBodyObj.GetValue('gra_quantidade') <> nil then
		begin
			ValStr := LBodyObj.GetValue('gra_quantidade').Value;
			Qtd := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 1.0);
		end;

		CodBarra := '';
		if LBodyObj.GetValue('codbarra') <> nil then
			CodBarra := Trim(LBodyObj.GetValue('codbarra').Value)
		else if LBodyObj.GetValue('gra_codbarra') <> nil then
			CodBarra := Trim(LBodyObj.GetValue('gra_codbarra').Value);

		Cor := '';
		if LBodyObj.GetValue('cor') <> nil then
			Cor := LBodyObj.GetValue('cor').Value
		else if LBodyObj.GetValue('gra_cor') <> nil then
			Cor := LBodyObj.GetValue('gra_cor').Value;

		ExistCod := 0;
		Query := TDatabase.Query;
		Query.Clear;
		Query.Add('SELECT FIRST 1 GRA_CODIGO, GRA_CODBARRA FROM GRADES WHERE GRA_PRO = :PRO AND GRA_TAM = :TAM');
		Query.AddParam('PRO', Pro);
		Query.AddParam('TAM', Tam);
		Query.Open;
		if not Query.Dataset.Eof then
		begin
			ExistCod := Query.Dataset.FieldByName('GRA_CODIGO').AsInteger;
			if CodBarra = '' then
				CodBarra := Trim(Query.Dataset.FieldByName('GRA_CODBARRA').AsString);
		end;

		if CodBarra = '' then
		begin
			if ExistCod > 0 then
				CodBarra := GerarEan13Grade(ExistCod, Pro, Tam);
		end;

		Query.Clear;
		if ExistCod > 0 then
		begin
			Query.Add('UPDATE GRADES SET ');
			Query.Add('GRA_VALOR = :VALOR, ');
			Query.Add('GRA_VALOR_DINHEIRO = :VALORDINHEIRO, ');
			Query.Add('GRA_VALOR_PRAZO = :VALORPRAZO, ');
			Query.Add('GRA_QUANTIDADE = :QUANTIDADE, ');
			Query.Add('GRA_CODBARRA = :CODBARRA ');
			if Cor <> '' then
				Query.Add(' , GRA_COR = :COR ');
			Query.Add('WHERE GRA_CODIGO = :CODIGO');
			Query.AddParam('CODIGO', ExistCod);
		end
		else
		begin
			Cod := GeraCodigo('GRADES', 'GRA_CODIGO');
			if CodBarra = '' then
				CodBarra := GerarEan13Grade(Cod, Pro, Tam);

			Query.Add('INSERT INTO GRADES (');
			Query.Add('GRA_CODIGO, GRA_PRO, GRA_TAM, GRA_VALOR, GRA_VALOR_DINHEIRO, GRA_VALOR_PRAZO, GRA_QUANTIDADE, GRA_CODBARRA, GRA_COR, GRA_CADASTRAR');
			Query.Add(') VALUES (');
			Query.Add(':CODIGO, :PRO, :TAM, :VALOR, :VALORDINHEIRO, :VALORPRAZO, :QUANTIDADE, :CODBARRA, :COR, ''S''');
			Query.Add(')');
			Query.AddParam('CODIGO', Cod);
			Query.AddParam('PRO', Pro);
			Query.AddParam('TAM', Tam);
		end;

		Query.AddParam('VALOR', Valor);
		Query.AddParam('VALORDINHEIRO', ValDinheiro);
		Query.AddParam('VALORPRAZO', ValPrazo);
		Query.AddParam('QUANTIDADE', Qtd);
		Query.AddParam('CODBARRA', CodBarra);
		if (ExistCod = 0) or (Cor <> '') then
			Query.AddParam('COR', Cor);
		Query.ExecSQL;

		Res.Send<TJSONObject>(TJSONObject.Create
			.AddPair('sucesso', TJSONBool.Create(True))
			.AddPair('gra_pro', TJSONNumber.Create(Pro))
			.AddPair('gra_tam', TJSONNumber.Create(Tam))
			.AddPair('gra_codbarra', CodBarra)
		).Status(THTTPStatus.Created);
	finally
	end;
end;

class procedure TGradesController.PostEmLote(Req: THorseRequest; Res: THorseResponse);
var
	Itens     : TGrades;
	aJson     : TJSONArray;
	oJsonValue: TJSONValue;
	oJson     : TJSONObject;
	LQuery    : iQuery;
	FDQuery   : TFDQuery;
	i         : Integer;
	LItemObj  : TJSONObject;
begin
	oJson   := Req.Body<TJSONObject>;
	aJson   := oJson.GetValue<TJSONArray>('itens');
	LQuery  := TDatabase.Query;
	FDQuery := TFDQuery(LQuery.Query);
	FDQuery.Close;
	FDQuery.SQL.Clear;
	FDQuery.SQL.Add('UPDATE OR INSERT INTO GRADES (GRA_CODIGO, GRA_PRO, GRA_VALOR, GRA_VALOR_DINHEIRO, GRA_VALOR_PRAZO, GRA_TAM, GRA_QUANTIDADE, GRA_CODBARRA, GRA_COR, GRA_CADASTRAR)');
	FDQuery.SQL.Add('VALUES (:GRA_CODIGO, :GRA_PRO, :GRA_VALOR, :GRA_VALOR_DINHEIRO, :GRA_VALOR_PRAZO, :GRA_TAM, :GRA_QUANTIDADE, :GRA_CODBARRA, :GRA_COR, ''S'')');
	FDQuery.SQL.Add('MATCHING (GRA_CODIGO)');
	// preparando para usar inseres via ArrayDML
	FDQuery.Params.ArraySize := aJson.Count;
	for i                    := 0 to Pred(aJson.Count) do
	begin
		oJsonValue := aJson.Items[i];
		Itens      := TGrades.Create(TDatabase.Connection).fromJson<TGrades>(oJsonValue.ToJson);
		try
			if oJsonValue is TJSONObject then
			begin
				LItemObj := TJSONObject(oJsonValue);
				if LItemObj.GetValue('valor_dinheiro') <> nil then
					Itens.ValorDinheiro := LItemObj.GetValue<Double>('valor_dinheiro')
				else if LItemObj.GetValue('valordinheiro') <> nil then
					Itens.ValorDinheiro := LItemObj.GetValue<Double>('valordinheiro')
				else if LItemObj.GetValue('gra_valor_dinheiro') <> nil then
					Itens.ValorDinheiro := LItemObj.GetValue<Double>('gra_valor_dinheiro');

				if LItemObj.GetValue('valor_prazo') <> nil then
					Itens.ValorPrazo := LItemObj.GetValue<Double>('valor_prazo')
				else if LItemObj.GetValue('valorprazo') <> nil then
					Itens.ValorPrazo := LItemObj.GetValue<Double>('valorprazo')
				else if LItemObj.GetValue('gra_valor_prazo') <> nil then
					Itens.ValorPrazo := LItemObj.GetValue<Double>('gra_valor_prazo');
			end;

			if (Trim(Itens.Codbarra) = '') and (Itens.Codigo > 0) then
				Itens.Codbarra := GerarEan13Grade(Itens.Codigo, Itens.Pro, Itens.Tam);

			FDQuery.ParamByName('GRA_CODIGO').AsIntegers[i]         := Itens.Codigo;
			FDQuery.ParamByName('GRA_PRO').AsIntegers[i]            := Itens.Pro;
			FDQuery.ParamByName('GRA_VALOR').AsCurrencys[i]         := Itens.Valor;
			FDQuery.ParamByName('GRA_VALOR_DINHEIRO').AsCurrencys[i]:= Itens.ValorDinheiro;
			FDQuery.ParamByName('GRA_VALOR_PRAZO').AsCurrencys[i]   := Itens.ValorPrazo;
			FDQuery.ParamByName('GRA_TAM').AsIntegers[i]            := Itens.Tam;
			FDQuery.ParamByName('GRA_QUANTIDADE').AsFloats[i]       := Itens.Quantidade;
			FDQuery.ParamByName('GRA_CODBARRA').AsStrings[i]        := Itens.Codbarra;
			FDQuery.ParamByName('GRA_COR').AsStrings[i]             := Itens.Cor;
		finally
			Itens.DisposeOf;
		end;
	end;
	// Executa as inseres em lote
	FDQuery.Execute(aJson.Count, 0);
	Res.Send<TJSONObject>(oJson);
end;

class procedure TGradesController.Put(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
	Grades: TGrades;
	LBodyObj: TJSONObject;
begin
	try
		LBodyObj := Req.Body<TJSONObject>;
		Grades := TGrades.Create(TDatabase.Connection).fromJson<TGrades>(Req.Body);
		if Assigned(LBodyObj) then
		begin
			if LBodyObj.GetValue('valor_dinheiro') <> nil then
				Grades.ValorDinheiro := LBodyObj.GetValue<Double>('valor_dinheiro')
			else if LBodyObj.GetValue('valordinheiro') <> nil then
				Grades.ValorDinheiro := LBodyObj.GetValue<Double>('valordinheiro')
			else if LBodyObj.GetValue('gra_valor_dinheiro') <> nil then
				Grades.ValorDinheiro := LBodyObj.GetValue<Double>('gra_valor_dinheiro');

			if LBodyObj.GetValue('valor_prazo') <> nil then
				Grades.ValorPrazo := LBodyObj.GetValue<Double>('valor_prazo')
			else if LBodyObj.GetValue('valorprazo') <> nil then
				Grades.ValorPrazo := LBodyObj.GetValue<Double>('valorprazo')
			else if LBodyObj.GetValue('gra_valor_prazo') <> nil then
				Grades.ValorPrazo := LBodyObj.GetValue<Double>('gra_valor_prazo');

			if (Trim(Grades.Codbarra) = '') and (Grades.Codigo > 0) then
				Grades.Codbarra := GerarEan13Grade(Grades.Codigo, Grades.Pro, Grades.Tam);
		end;
		Grades.SalvaNoBanco(1);
		Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Grades.ToJson) as TJSONObject);
	finally
		Grades.DisposeOf;
	end;
end;

class procedure TGradesController.Router;
begin
	THorse.Group
  	.Prefix('/v1')
    .Route('/grades')
    	.Get(Get)
      .Post(Post)
      .Put(Put)
    .&End
    .Group
        .Prefix('/v1')
    .Route('/grades/:id')
    	.Get(GetForID)
      .Delete(Delete)
    .&End
    .Group
        .Prefix('/v1')
    .Route('/grades/produto/:id')
    	.Get(GetGradeProduto)
    .&End
    .Group
        .Prefix('/v1')
    .Route('/grades/codbarra/:codbarra')
    	.Get(GetPorCodbarra)
    .&End
    .Group
        .Prefix('/v1')
    .Route('/grades/emLote')
    	.Post(PostEmLote)
    .&End
end;

end.
