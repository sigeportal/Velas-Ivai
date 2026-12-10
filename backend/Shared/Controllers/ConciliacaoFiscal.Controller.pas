unit ConciliacaoFiscal.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.Json,
  DB,
  UnitConnection.Model.Interfaces,
  DataSet.Serialize,
  System.Generics.Collections,
  System.Math;

type
  TConciliacaoFiscalGroup = class
  public
    MasterCode: Integer;
    MasterNome: string;
    EstoqueContabil: Double;
    TotalEstoqueFisicoVinculados: Double;
    GerarFiscal: string;
    Vinculados: TJSONArray;
    constructor Create;
    destructor Destroy; override;
  end;

  TConciliacaoFiscalController = class
  public
    class procedure Registrar;
    class procedure GetComparativo(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
    class procedure PostVincular(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
    class procedure PostMapearDAV(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
  end;

implementation

uses
  UnitDatabase,
  UnitProdutos.Model,
  UnitFunctions;

{ TConciliacaoFiscalGroup }

constructor TConciliacaoFiscalGroup.Create;
begin
  inherited Create;
  MasterCode := 0;
  MasterNome := '';
  EstoqueContabil := 0.0;
  TotalEstoqueFisicoVinculados := 0.0;
  GerarFiscal := 'S';
  Vinculados := TJSONArray.Create;
end;

destructor TConciliacaoFiscalGroup.Destroy;
begin
  if Vinculados <> nil then
    Vinculados.Free;
  inherited Destroy;
end;

{ TConciliacaoFiscalController }

class procedure TConciliacaoFiscalController.Registrar;
begin
  THorse.Get('/v1/conciliacao/comparativo', GetComparativo);
  THorse.Post('/v1/conciliacao/vincular', PostVincular);
  THorse.Post('/v1/conciliacao/mapear-dav', PostMapearDAV);
end;

class procedure TConciliacaoFiscalController.GetComparativo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  QueryMaster: iQuery;
  GroupsMap: TObjectDictionary<Integer, TConciliacaoFiscalGroup>;
  Group: TConciliacaoFiscalGroup;
  GroupKey: Integer;
  Cod, CodFiscal, MasterCode: Integer;
  Nome, FiscalGerar, Filtro: string;
  Estoque: Double;
  ResArray: TJSONArray;
  ResPayload: TJSONObject;
  GroupObj, ItemObj: TJSONObject;
  KeysList: TList<Integer>;
  PagedKeysList: TList<Integer>;
  i, Page, Limit, TotalRegistros, TotalPaginas, StartIdx, EndIdx: Integer;
  TotalEstoqueFisico, DifEstoque: Double;
  InClause: string;
  PassouFiltro: Boolean;
begin
  Page := 1;
  Limit := 50;
  Filtro := '';

  if Req.Query.ContainsKey('page') then
    Page := Max(1, StrToIntDef(Req.Query.Items['page'], 1));
  if Req.Query.ContainsKey('limit') then
    Limit := Max(1, StrToIntDef(Req.Query.Items['limit'], 50));
  if Req.Query.ContainsKey('filtro') then
    Filtro := Trim(Req.Query.Items['filtro']).ToUpper;

  GroupsMap := TObjectDictionary<Integer, TConciliacaoFiscalGroup>.Create([doOwnsValues]);
  KeysList := TList<Integer>.Create;
  PagedKeysList := TList<Integer>.Create;
  ResArray := TJSONArray.Create;
  ResPayload := TJSONObject.Create;
  try
    Query := TDatabase.Query;
    Query.Clear;
    Query.Add('SELECT PRO_CODIGO, PRO_NOME, COALESCE(PRO_QUANTIDADE, 0) AS PRO_QUANTIDADE,');
    Query.Add('COALESCE(PRO_COD_FISCAL, 0) AS PRO_COD_FISCAL, COALESCE(PRO_FISCAL_GERAR, ''S'') AS PRO_FISCAL_GERAR');
    Query.Add('FROM PRODUTOS WHERE COALESCE(PRO_ESTADO, ''ATIVO'') = ''ATIVO'' ORDER BY PRO_CODIGO');
    Query.Open;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      Cod := Query.DataSet.FieldByName('PRO_CODIGO').AsInteger;
      Nome := Query.DataSet.FieldByName('PRO_NOME').AsString;
      Estoque := Query.DataSet.FieldByName('PRO_QUANTIDADE').AsFloat;
      CodFiscal := Query.DataSet.FieldByName('PRO_COD_FISCAL').AsInteger;
      FiscalGerar := Query.DataSet.FieldByName('PRO_FISCAL_GERAR').AsString;
      if Trim(FiscalGerar) = '' then
        FiscalGerar := 'S';

      if CodFiscal > 0 then
        MasterCode := CodFiscal
      else
        MasterCode := Cod;

      if not GroupsMap.TryGetValue(MasterCode, Group) then
      begin
        Group := TConciliacaoFiscalGroup.Create;
        Group.MasterCode := MasterCode;
        Group.MasterNome := Nome;
        Group.GerarFiscal := FiscalGerar;
        GroupsMap.Add(MasterCode, Group);
      end;

      Group.TotalEstoqueFisicoVinculados := Group.TotalEstoqueFisicoVinculados + Estoque;

      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Cod));
      ItemObj.AddPair('nome', Nome);
      ItemObj.AddPair('estoqueFisico', TJSONNumber.Create(Estoque));
      Group.Vinculados.AddElement(ItemObj);

      Query.DataSet.Next;
    end;

    // Aplica filtro de pesquisa se houver
    for GroupKey in GroupsMap.Keys do
    begin
      if GroupsMap.TryGetValue(GroupKey, Group) then
      begin
        PassouFiltro := True;
        if Filtro <> '' then
        begin
          PassouFiltro := (Pos(Filtro, UpperCase(Group.MasterNome)) > 0) or
                          (Pos(Filtro, IntToStr(Group.MasterCode)) > 0);
        end;

        if PassouFiltro then
          KeysList.Add(GroupKey);
      end;
    end;

    // Ordena por codigo
    KeysList.Sort;
    TotalRegistros := KeysList.Count;
    TotalPaginas := Max(1, Ceil(TotalRegistros / Limit));

    StartIdx := (Page - 1) * Limit;
    EndIdx := Min(StartIdx + Limit - 1, TotalRegistros - 1);

    if (StartIdx <= EndIdx) and (StartIdx < TotalRegistros) then
    begin
      InClause := '';
      for i := StartIdx to EndIdx do
      begin
        GroupKey := KeysList[i];
        PagedKeysList.Add(GroupKey);
        if InClause = '' then
          InClause := IntToStr(GroupKey)
        else
          InClause := InClause + ',' + IntToStr(GroupKey);
      end;

      // Busca dados fiscais em lote para a pagina atual (1 unica query rápida!)
      if InClause <> '' then
      begin
        try
          QueryMaster := TDatabase.QueryFiscal;
          QueryMaster.Clear;
          QueryMaster.Add('SELECT PRO_CODIGO, PRO_NOME, COALESCE(PRO_QUANTIDADE, 0) AS PRO_QUANTIDADE,');
          QueryMaster.Add('COALESCE(PRO_FISCAL_GERAR, ''S'') AS PRO_FISCAL_GERAR FROM PRODUTOS');
          QueryMaster.Add('WHERE PRO_CODIGO IN (' + InClause + ')');
          QueryMaster.Open;

          while not QueryMaster.DataSet.Eof do
          begin
            GroupKey := QueryMaster.DataSet.FieldByName('PRO_CODIGO').AsInteger;
            if GroupsMap.TryGetValue(GroupKey, Group) then
            begin
              Group.MasterNome := QueryMaster.DataSet.FieldByName('PRO_NOME').AsString;
              Group.EstoqueContabil := QueryMaster.DataSet.FieldByName('PRO_QUANTIDADE').AsFloat;
              Group.GerarFiscal := QueryMaster.DataSet.FieldByName('PRO_FISCAL_GERAR').AsString;
              if Trim(Group.GerarFiscal) = '' then
                Group.GerarFiscal := 'S';
            end;
            QueryMaster.DataSet.Next;
          end;
        except
        end;
      end;

      // Monta os objetos de resposta da página
      for i := 0 to Pred(PagedKeysList.Count) do
      begin
        GroupKey := PagedKeysList[i];
        if GroupsMap.TryGetValue(GroupKey, Group) then
        begin
          TotalEstoqueFisico := Group.TotalEstoqueFisicoVinculados;
          DifEstoque := Group.EstoqueContabil - TotalEstoqueFisico;

          GroupObj := TJSONObject.Create;
          GroupObj.AddPair('codigoFiscal', TJSONNumber.Create(Group.MasterCode));
          GroupObj.AddPair('nomeFiscal', Group.MasterNome);
          GroupObj.AddPair('descFiscal', Group.MasterNome);
          GroupObj.AddPair('estoqueContabil', TJSONNumber.Create(Group.EstoqueContabil));
          GroupObj.AddPair('totalEstoqueFisicoVinculados', TJSONNumber.Create(TotalEstoqueFisico));
          GroupObj.AddPair('estoqueFisicoTotal', TJSONNumber.Create(TotalEstoqueFisico));
          GroupObj.AddPair('diferencaEstoque', TJSONNumber.Create(DifEstoque));
          GroupObj.AddPair('diferencaTotal', TJSONNumber.Create(DifEstoque));
          GroupObj.AddPair('gerarFiscal', Group.GerarFiscal);

          if Group.Vinculados <> nil then
          begin
            GroupObj.AddPair('vinculados', TJSONObject.ParseJSONValue(Group.Vinculados.ToJSON) as TJSONArray);
            GroupObj.AddPair('itens', TJSONObject.ParseJSONValue(Group.Vinculados.ToJSON) as TJSONArray);
          end
          else
          begin
            GroupObj.AddPair('vinculados', TJSONArray.Create);
            GroupObj.AddPair('itens', TJSONArray.Create);
          end;

          ResArray.AddElement(GroupObj);
        end;
      end;
    end;

    ResPayload.AddPair('pagina', TJSONNumber.Create(Page));
    ResPayload.AddPair('limite', TJSONNumber.Create(Limit));
    ResPayload.AddPair('totalRegistros', TJSONNumber.Create(TotalRegistros));
    ResPayload.AddPair('totalPaginas', TJSONNumber.Create(TotalPaginas));
    ResPayload.AddPair('dados', ResArray);

    Res.Send<TJSONObject>(ResPayload).Status(THTTPStatus.OK);
  finally
    PagedKeysList.Free;
    KeysList.Free;
    GroupsMap.Free;
  end;
end;

class procedure TConciliacaoFiscalController.PostVincular(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  BodyObj: TJSONObject;
  JsonVal: TJSONValue;
  CodProduto, CodFiscal: Integer;
  Query: iQuery;
  ResObj: TJSONObject;
begin
  JsonVal := nil;
  BodyObj := nil;
  if Req.Body <> '' then
  begin
    JsonVal := TJSONObject.ParseJSONValue(Req.Body);
    if (JsonVal <> nil) and (JsonVal is TJSONObject) then
      BodyObj := TJSONObject(JsonVal);
  end;

  if BodyObj = nil then
  begin
    ResObj := TJSONObject.Create;
    ResObj.AddPair('sucesso', TJSONBool.Create(False));
    ResObj.AddPair('mensagem', 'Payload JSON invalido');
    Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.BadRequest);
    Exit;
  end;

  try
    CodProduto := 0;
    if BodyObj.GetValue('codigoProduto') <> nil then
      CodProduto := StrToIntDef(BodyObj.GetValue('codigoProduto').Value, 0)
    else if BodyObj.GetValue('pro_codigo') <> nil then
      CodProduto := StrToIntDef(BodyObj.GetValue('pro_codigo').Value, 0)
    else if BodyObj.GetValue('codigo') <> nil then
      CodProduto := StrToIntDef(BodyObj.GetValue('codigo').Value, 0);

    CodFiscal := 0;
    if BodyObj.GetValue('codigoFiscal') <> nil then
      CodFiscal := StrToIntDef(BodyObj.GetValue('codigoFiscal').Value, 0)
    else if BodyObj.GetValue('pro_cod_fiscal') <> nil then
      CodFiscal := StrToIntDef(BodyObj.GetValue('pro_cod_fiscal').Value, 0)
    else if BodyObj.GetValue('proCodFiscal') <> nil then
      CodFiscal := StrToIntDef(BodyObj.GetValue('proCodFiscal').Value, 0);

    if (CodProduto <= 0) or (CodFiscal < 0) then
    begin
      ResObj := TJSONObject.Create;
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Codigo de produto invalido');
      Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    Query := TDatabase.Query;
    Query.Clear;
    Query.Add('UPDATE PRODUTOS SET PRO_COD_FISCAL = :COD_FISCAL WHERE PRO_CODIGO = :COD_PROD');
    Query.AddParam('COD_FISCAL', CodFiscal);
    Query.AddParam('COD_PROD', CodProduto);
    Query.ExecSQL;

    ResObj := TJSONObject.Create;
    ResObj.AddPair('sucesso', TJSONBool.Create(True));
    ResObj.AddPair('mensagem', 'Produto vinculado com sucesso');
    Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.OK);
  finally
    if JsonVal <> nil then
      JsonVal.Free;
  end;
end;

class procedure TConciliacaoFiscalController.PostMapearDAV(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  JsonVal: TJSONValue;
  ItensArr: TJSONArray;
  ItemObj: TJSONObject;
  OutItem: TJSONObject;
  OutArr: TJSONArray;
  i: Integer;
  CodOrig, CodFiscal, CodResult: Integer;
  NomeOrig, NomeFiscal, Ncm, Cfop: string;
  Qtd, Valor: Double;
  QueryProd, QueryFiscal: iQuery;
  ValStr: string;
  NcmNorm, NcmSoDigitos: string;
  c: Char;
begin
  JsonVal := nil;
  ItensArr := nil;
  if Req.Body <> '' then
    JsonVal := TJSONObject.ParseJSONValue(Req.Body);

  if JsonVal is TJSONArray then
    ItensArr := TJSONArray(JsonVal)
  else if (JsonVal is TJSONObject) and (TJSONObject(JsonVal).GetValue('itens') is TJSONArray) then
    ItensArr := TJSONArray(TJSONObject(JsonVal).GetValue('itens'))
  else if (JsonVal is TJSONObject) and (TJSONObject(JsonVal).GetValue('items') is TJSONArray) then
    ItensArr := TJSONArray(TJSONObject(JsonVal).GetValue('items'));

  OutArr := TJSONArray.Create;

  if ItensArr <> nil then
  begin
    for i := 0 to Pred(ItensArr.Count) do
    begin
      if not (ItensArr.Items[i] is TJSONObject) then
        Continue;
      ItemObj := TJSONObject(ItensArr.Items[i]);

      CodOrig := 0;
      if ItemObj.GetValue('produto') <> nil then
        CodOrig := StrToIntDef(ItemObj.GetValue('produto').Value, 0)
      else if ItemObj.GetValue('codigo') <> nil then
        CodOrig := StrToIntDef(ItemObj.GetValue('codigo').Value, 0)
      else if ItemObj.GetValue('pro_codigo') <> nil then
        CodOrig := StrToIntDef(ItemObj.GetValue('pro_codigo').Value, 0);

      NomeOrig := '';
      if ItemObj.GetValue('nome') <> nil then
        NomeOrig := ItemObj.GetValue('nome').Value
      else if ItemObj.GetValue('descricao') <> nil then
        NomeOrig := ItemObj.GetValue('descricao').Value;

      Qtd := 0.0;
      if ItemObj.GetValue('quantidade') <> nil then
      begin
        ValStr := ItemObj.GetValue('quantidade').Value;
        Qtd := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
      end;

      Valor := 0.0;
      if ItemObj.GetValue('valor') <> nil then
      begin
        ValStr := ItemObj.GetValue('valor').Value;
        Valor := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
      end;

      CodResult := CodOrig;
      NomeFiscal := NomeOrig;
      Ncm := '';
      Cfop := '';

      if CodOrig > 0 then
      begin
        QueryProd := TDatabase.Query;
        QueryProd.Clear;
        QueryProd.Add('SELECT PRO_CODIGO, PRO_NOME, COALESCE(PRO_COD_FISCAL, 0) AS PRO_COD_FISCAL,');
        QueryProd.Add('COALESCE(PRO_NCM, '''') AS PRO_NCM, COALESCE(PRO_CFOP, '''') AS PRO_CFOP FROM PRODUTOS WHERE PRO_CODIGO = :COD');
        QueryProd.AddParam('COD', CodOrig);
        QueryProd.Open;

        if not QueryProd.DataSet.IsEmpty then
        begin
          CodFiscal := QueryProd.DataSet.FieldByName('PRO_COD_FISCAL').AsInteger;
          Ncm := QueryProd.DataSet.FieldByName('PRO_NCM').AsString;
          Cfop := QueryProd.DataSet.FieldByName('PRO_CFOP').AsString;
          if Trim(NomeOrig) = '' then
            NomeFiscal := QueryProd.DataSet.FieldByName('PRO_NOME').AsString;

          if CodFiscal > 0 then
          begin
            try
              QueryFiscal := TDatabase.QueryFiscal;
              QueryFiscal.Clear;
              QueryFiscal.Add('SELECT PRO_CODIGO, PRO_NOME, COALESCE(PRO_NCM, '''') AS PRO_NCM,');
              QueryFiscal.Add('COALESCE(PRO_CFOP, '''') AS PRO_CFOP FROM PRODUTOS WHERE PRO_CODIGO = :COD');
              QueryFiscal.AddParam('COD', CodFiscal);
              QueryFiscal.Open;
            except
              QueryFiscal := nil;
            end;

            if (QueryFiscal = nil) or (QueryFiscal.DataSet.IsEmpty) then
            begin
              QueryFiscal := TDatabase.Query;
              QueryFiscal.Clear;
              QueryFiscal.Add('SELECT PRO_CODIGO, PRO_NOME, COALESCE(PRO_NCM, '''') AS PRO_NCM,');
              QueryFiscal.Add('COALESCE(PRO_CFOP, '''') AS PRO_CFOP FROM PRODUTOS WHERE PRO_CODIGO = :COD');
              QueryFiscal.AddParam('COD', CodFiscal);
              QueryFiscal.Open;
            end;

            if not QueryFiscal.DataSet.IsEmpty then
            begin
              CodResult := CodFiscal;
              NomeFiscal := QueryFiscal.DataSet.FieldByName('PRO_NOME').AsString;
              if QueryFiscal.DataSet.FieldByName('PRO_NCM').AsString <> '' then
                Ncm := QueryFiscal.DataSet.FieldByName('PRO_NCM').AsString;
              if QueryFiscal.DataSet.FieldByName('PRO_CFOP').AsString <> '' then
                Cfop := QueryFiscal.DataSet.FieldByName('PRO_CFOP').AsString;
            end;
          end;
        end;
      end;

      // Normaliza NCM: garante 8 dígitos, trunca se maior, corrige zeros
      NcmNorm := Trim(Ncm.Replace(' ', ''));
      // Remove qualquer caracter não-numérico
      NcmSoDigitos := '';
      for c in NcmNorm do
        if CharInSet(c, ['0'..'9']) then
          NcmSoDigitos := NcmSoDigitos + c;
      // Trunca para 8 dígitos (corrige o bug do 0000000000 com 10 dígitos)
      if Length(NcmSoDigitos) > 8 then
        NcmSoDigitos := Copy(NcmSoDigitos, Length(NcmSoDigitos) - 7, 8);
      // Preenche zeros à esquerda se menor que 8
      while Length(NcmSoDigitos) < 8 do
        NcmSoDigitos := '0' + NcmSoDigitos;
      Ncm := NcmSoDigitos;

      OutItem := TJSONObject.Create;
      OutItem.AddPair('produtoOriginal', TJSONNumber.Create(CodOrig));
      OutItem.AddPair('produtoFiscal', TJSONNumber.Create(CodResult));
      OutItem.AddPair('nomeFiscal', NomeFiscal);
      OutItem.AddPair('quantidade', TJSONNumber.Create(Qtd));
      OutItem.AddPair('valor', TJSONNumber.Create(Valor));
      OutItem.AddPair('ncm', Ncm);
      OutItem.AddPair('cfop', Cfop);
      
      // Aliases for compatibility
      OutItem.AddPair('produto', TJSONNumber.Create(CodResult));
      OutItem.AddPair('codigo', TJSONNumber.Create(CodResult));
      OutItem.AddPair('codigo_original', TJSONNumber.Create(CodOrig));
      OutItem.AddPair('descricao', NomeFiscal);

      OutArr.AddElement(OutItem);
    end;
  end;

  if JsonVal <> nil then
    JsonVal.Free;

  Res.Send<TJSONArray>(OutArr).Status(THTTPStatus.OK);
end;

initialization
  Swagger
    .Path('conciliacao/comparativo')
      .Tag('conciliacao')
      .GET('Comparativo de Estoque', 'Retorna comparativo de estoque agrupado por produto fiscal master')
        .AddResponse(200, 'Sucesso')
        .&End
      .&End
    .&End
    .Path('conciliacao/vincular')
      .Tag('conciliacao')
      .POST('Vincular Produto Fiscal', 'Vincula um produto operacional a um codigo fiscal master')
        .AddResponse(200, 'Sucesso')
        .&End
      .&End
    .&End
    .Path('conciliacao/mapear-dav')
      .Tag('conciliacao')
      .POST('Mapear DAV', 'Substitui itens operacionais pelos respectivos dados do produto fiscal master')
        .AddResponse(200, 'Sucesso')
        .&End
      .&End
    .&End;

end.
