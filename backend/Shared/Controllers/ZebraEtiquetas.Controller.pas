unit ZebraEtiquetas.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  System.SysUtils,
  System.JSON;

type
  TItemEtiquetaZebra = class
  private
    Fcodigo: string;
    Fdescricao: string;
    Fpreco: Double;
    Ftamanho: string;
    FqtdEtiquetas: Integer;
  public
    property codigo: string read Fcodigo write Fcodigo;
    property descricao: string read Fdescricao write Fdescricao;
    property preco: Double read Fpreco write Fpreco;
    property tamanho: string read Ftamanho write Ftamanho;
    property qtdEtiquetas: Integer read FqtdEtiquetas write FqtdEtiquetas;
  end;

  TZebraEtiquetasController = class
  public
    class procedure Registrar;
    class procedure GerarZPL(Req: THorseRequest; Res: THorseResponse; Next: TProc);
  end;

implementation

class procedure TZebraEtiquetasController.GerarZPL(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  ItensArray: TJSONArray;
  BodyObj, ResObj, ItemObj: TJSONObject;
  JsonElement: TJSONValue;
  ZPLBuilder: TStringBuilder;
  CodigoStr, DescricaoStr, TamanhoStr: string;
  PrecoVal: Double;
  QtdEtiquetas: Integer;
  PrecoFormated: string;
  I: Integer;
begin
  ItensArray := nil;
  BodyObj := nil;

  if Req.Body<TJSONArray> <> nil then
    ItensArray := Req.Body<TJSONArray>
  else if Req.Body<TJSONObject> <> nil then
  begin
    BodyObj := Req.Body<TJSONObject>;
    if not BodyObj.TryGetValue<TJSONArray>('itens', ItensArray) then
      if not BodyObj.TryGetValue<TJSONArray>('items', ItensArray) then
        if not BodyObj.TryGetValue<TJSONArray>('etiquetas', ItensArray) then
          ItensArray := nil;
  end;

  if (not Assigned(ItensArray)) or (ItensArray.Count = 0) then
  begin
    ResObj := TJSONObject.Create;
    ResObj.AddPair('sucesso', TJSONBool.Create(False));
    ResObj.AddPair('mensagem', 'Lista de itens para etiquetas nao informada ou vazia.');
    ResObj.AddPair('zpl', '');
    Res.Status(THTTPStatus.BadRequest).Send<TJSONObject>(ResObj);
    Exit;
  end;

  ZPLBuilder := TStringBuilder.Create;
  try
    I := 0;
    while I < ItensArray.Count do
    begin
      ZPLBuilder.AppendLine('^XA');
      ZPLBuilder.AppendLine('^MMT');
      ZPLBuilder.AppendLine('^MCY');
      ZPLBuilder.AppendLine('~SD15');
      ZPLBuilder.AppendLine('^POI');
      ZPLBuilder.AppendLine('^CI13');

      // Coluna 1
      JsonElement := ItensArray.Items[I];
      if (JsonElement is TJSONObject) then
      begin
        ItemObj := TJSONObject(JsonElement);
        if not ItemObj.TryGetValue<string>('codigo', CodigoStr) then CodigoStr := '0';
        if not ItemObj.TryGetValue<string>('descricao', DescricaoStr) then
          if not ItemObj.TryGetValue<string>('nome', DescricaoStr) then DescricaoStr := 'PRODUTO';
        if not ItemObj.TryGetValue<Double>('preco', PrecoVal) then
          if not ItemObj.TryGetValue<Double>('valor', PrecoVal) then PrecoVal := 0.0;
        if not ItemObj.TryGetValue<string>('tamanho', TamanhoStr) then
          if not ItemObj.TryGetValue<string>('tam', TamanhoStr) then TamanhoStr := '';

        PrecoFormated := FormatFloat('0.00', PrecoVal / 10.0);

        if Trim(TamanhoStr) <> '' then
        begin
          if UpperCase(TamanhoStr).StartsWith('TAM') then
            ZPLBuilder.AppendLine('^FO20,14^FB380,1,0,C,0^A0N,26,24^FD' + UpperCase(TamanhoStr) + '^FS')
          else if Length(TamanhoStr) <= 3 then
            ZPLBuilder.AppendLine('^FO20,14^FB380,1,0,C,0^A0N,26,24^FDTAM: ' + UpperCase(TamanhoStr) + '^FS')
          else
            ZPLBuilder.AppendLine('^FO20,14^FB380,1,0,C,0^A0N,26,24^FDTAMANHO: ' + UpperCase(TamanhoStr) + '^FS');
          ZPLBuilder.AppendLine('^FO20,44^FB380,1,0,C,0^A0N,20,18^FD' + UpperCase(DescricaoStr) + '^FS');
        end
        else
          ZPLBuilder.AppendLine('^FO20,26^FB380,2,2,C,0^A0N,22,22^FD' + UpperCase(DescricaoStr) + '^FS');

        if (Length(CodigoStr) = 13) and (StrToInt64Def(CodigoStr, -1) > 0) then
          ZPLBuilder.AppendLine('^FO115,74^BY2,,52^BEN,52,Y,N^FD' + CodigoStr + '^FS')
        else
          ZPLBuilder.AppendLine('^FO115,74^BY2,,52^BCN,52,Y,N,N^FD' + CodigoStr + '^FS');

        ZPLBuilder.AppendLine('^FO20,168^FB380,1,0,C,0^A0N,16,18^FH\^FDNO CART\C7O / A PRAZO^FS');
        ZPLBuilder.AppendLine('^FO55,205^A0N,30,25^FD10 X R$^FS');
        ZPLBuilder.AppendLine('^FO165,190^A0N,70,60^FD' + PrecoFormated + '^FS');

        ZPLBuilder.AppendLine('^FO20,270^FB380,1,0,C,0^A0N,16,18^FDC/ DESCONTO DEBITO / PIX^FS');
        ZPLBuilder.AppendLine('^FO55,310^A0N,20,20^FDR$^FS');
        ZPLBuilder.AppendLine('^FO135,294^A0N,70,60^FD' + FormatFloat('0.00', PrecoVal * 0.95) + '^FS');

        ZPLBuilder.AppendLine('^FO20,370^FB380,1,0,C,0^A0N,16,18^FH\^FDC/ DESCONTO NO DINHEIRO (ESP\90CIE)^FS');
        ZPLBuilder.AppendLine('^FO55,410^A0N,20,20^FDR$^FS');
        ZPLBuilder.AppendLine('^FO135,394^A0N,70,60^FD' + FormatFloat('0.00', PrecoVal * 0.90) + '^FS');
      end;

      // Coluna 2 (se houver)
      if (I + 1 < ItensArray.Count) then
      begin
        JsonElement := ItensArray.Items[I + 1];
        if (JsonElement is TJSONObject) then
        begin
          ItemObj := TJSONObject(JsonElement);
          if not ItemObj.TryGetValue<string>('codigo', CodigoStr) then CodigoStr := '0';
          if not ItemObj.TryGetValue<string>('descricao', DescricaoStr) then
            if not ItemObj.TryGetValue<string>('nome', DescricaoStr) then DescricaoStr := 'PRODUTO';
          if not ItemObj.TryGetValue<Double>('preco', PrecoVal) then
            if not ItemObj.TryGetValue<Double>('valor', PrecoVal) then PrecoVal := 0.0;
          if not ItemObj.TryGetValue<string>('tamanho', TamanhoStr) then
            if not ItemObj.TryGetValue<string>('tam', TamanhoStr) then TamanhoStr := '';

          PrecoFormated := FormatFloat('0.00', PrecoVal / 10.0);

          if Trim(TamanhoStr) <> '' then
          begin
            if UpperCase(TamanhoStr).StartsWith('TAM') then
              ZPLBuilder.AppendLine('^FO440,14^FB380,1,0,C,0^A0N,26,24^FD' + UpperCase(TamanhoStr) + '^FS')
            else if Length(TamanhoStr) <= 3 then
              ZPLBuilder.AppendLine('^FO440,14^FB380,1,0,C,0^A0N,26,24^FDTAM: ' + UpperCase(TamanhoStr) + '^FS')
            else
              ZPLBuilder.AppendLine('^FO440,14^FB380,1,0,C,0^A0N,26,24^FDTAMANHO: ' + UpperCase(TamanhoStr) + '^FS');
            ZPLBuilder.AppendLine('^FO440,44^FB380,1,0,C,0^A0N,20,18^FD' + UpperCase(DescricaoStr) + '^FS');
          end
          else
            ZPLBuilder.AppendLine('^FO440,26^FB380,2,2,C,0^A0N,22,22^FD' + UpperCase(DescricaoStr) + '^FS');

          if (Length(CodigoStr) = 13) and (StrToInt64Def(CodigoStr, -1) > 0) then
            ZPLBuilder.AppendLine('^FO535,74^BY2,,52^BEN,52,Y,N^FD' + CodigoStr + '^FS')
          else
            ZPLBuilder.AppendLine('^FO535,74^BY2,,52^BCN,52,Y,N,N^FD' + CodigoStr + '^FS');

          ZPLBuilder.AppendLine('^FO440,168^FB380,1,0,C,0^A0N,16,18^FH\^FDNO CART\C7O / A PRAZO^FS');
          ZPLBuilder.AppendLine('^FO475,205^A0N,30,25^FD10 X R$^FS');
          ZPLBuilder.AppendLine('^FO585,190^A0N,70,60^FD' + PrecoFormated + '^FS');

          ZPLBuilder.AppendLine('^FO440,270^FB380,1,0,C,0^A0N,16,18^FDC/ DESCONTO DEBITO / PIX^FS');
          ZPLBuilder.AppendLine('^FO475,310^A0N,20,20^FDR$^FS');
          ZPLBuilder.AppendLine('^FO555,294^A0N,70,60^FD' + FormatFloat('0.00', PrecoVal * 0.95) + '^FS');

          ZPLBuilder.AppendLine('^FO440,370^FB380,1,0,C,0^A0N,16,18^FH\^FDC/ DESCONTO NO DINHEIRO (ESP\90CIE)^FS');
          ZPLBuilder.AppendLine('^FO475,410^A0N,20,20^FDR$^FS');
          ZPLBuilder.AppendLine('^FO555,394^A0N,70,60^FD' + FormatFloat('0.00', PrecoVal * 0.90) + '^FS');
        end;
      end;

      ZPLBuilder.AppendLine('^PQ1');
      ZPLBuilder.AppendLine('^XZ');
      ZPLBuilder.AppendLine('^PH');
      ZPLBuilder.AppendLine('^MCY');

      Inc(I, 2);
    end;

    ResObj := TJSONObject.Create;
    ResObj.AddPair('zpl', ZPLBuilder.ToString);
    ResObj.AddPair('sucesso', TJSONBool.Create(True));
    ResObj.AddPair('mensagem', 'ZPL gerado com sucesso.');

    Res.Status(THTTPStatus.OK).Send<TJSONObject>(ResObj);
  finally
    ZPLBuilder.Free;
  end;
end;

class procedure TZebraEtiquetasController.Registrar;
begin
  THorse.Post('/etiquetas/zebra', GerarZPL);
  THorse.Post('/v1/etiquetas/zebra', GerarZPL);
end;

initialization
  Swagger
    .Path('etiquetas/zebra')
      .Tag('Etiquetas')
      .POST('Gerar Comandos ZPL para Impressora Zebra', 'Gera string ZPLII formatada a partir de uma lista de produtos e quantidades')
        .AddResponse(200, 'Operacao realizada').&End
        .AddResponse(400, 'Requisicao invalida').&End
        .AddResponse(500, 'Erro interno').&End
      .&End
    .&End;

end.
