//Atualizacoes:
//2026.12.01 - Criada: API de cobranca (boleto com Pix) v3 do Banco Inter sem o ACBr: Indy + OpenSSL, com o certificado e a chave
//             da integracao (CON_CERTIFICADOCRT/CON_CERTIFICADOKEY) gravados em arquivos temporarios so durante a requisicao.
//             Port do FormBoletosAPIRegistro do Firenet: registrar, detalhar, cancelar e liquidar (InterLiquidarBoletos), mais o PDF.
//             Documentacao: https://developers.inter.co/references/cobranca-bolepix
unit BoletosAPIInter;

interface

uses System.SysUtils, System.Classes, System.JSON, IdHTTP, DataModFirenet;

type
  TInterAPI = class
  private
    FDM: TDMFirenet;
    FConta: Integer;
    FClientID, FClientSecret: String;
    FArquivoCRT, FArquivoKEY: String;
    FLog: TStrings;
    function CriarHTTP: TIdHTTP;
    function Token: String;
    function Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
    function AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
    function MontarCobranca: TJSONObject;
    procedure AtualizarPeloDetalhe(Codigo: Integer; Detalhe: TJSONObject);
    procedure LiquidarItem(Item: TJSONObject; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    destructor Destroy; override;
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray);
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray);
    procedure Cancelar(Codigo: Integer; const Motivo: String; Resultados: TJSONArray);
    function PDF(Codigo: Integer): String;
    procedure Liquidar(const TipoData: String; DataInicial, DataFinal: TDate; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
  end;

const
  BANCO_INTER=77;

implementation
uses System.IOUtils, System.Math, System.StrUtils, System.SyncObjs, System.Generics.Collections, IdSSLOpenSSL, BoletosComum;

const
  URLBase='https://cdpj.partners.bancointer.com.br'; //sandbox: https://cdpj-sandbox.partners.uatinter.co
  Escopos='boleto-cobranca.read boleto-cobranca.write';
  TamanhoLog=4000; //o retorno da pesquisa e do PDF pode ser grande: o log guarda so o comeco.

type
  TTokenInter=record
    Token: String;
    Validade: TDateTime;
  end;

var
  //o Inter limita a emissao de tokens por minuto: cada token vale 1 hora e fica guardado por client_id.
  Tokens: TDictionary<String,TTokenInter>;
  TokensLock: TCriticalSection;

function Texto(Obj: TJSONObject; const Caminho: String): String;
//valor pelo caminho (ex.: 'boleto.nossoNumero'); vazio se nao existir ou vier null.
var V: TJSONValue;
begin
  Result:='';
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if Assigned(V) and not (V is TJSONNull) and not (V is TJSONObject) and not (V is TJSONArray) then
  Result:=V.Value;
end;

function Numero(Obj: TJSONObject; const Caminho: String; Padrao: Extended = 0): Extended;
var V: TJSONValue;
begin
  Result:=Padrao;
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if V is TJSONNumber then Result:=TJSONNumber(V).AsDouble else
  if V is TJSONString then Result:=StrToFloatDef(V.Value,Padrao,TFormatSettings.Invariant);
end;

function Logico(Obj: TJSONObject; const Caminho: String; Padrao: Boolean): Boolean;
var V: TJSONValue;
begin
  Result:=Padrao;
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if V is TJSONBool then Result:=TJSONBool(V).AsBoolean;
end;

function DataISO(const Valor: String): TDate;
//aaaa-mm-dd (pode vir com a hora depois). Invalida = hoje.
var D: TDateTime;
begin
  if TryEncodeDate(StrToIntDef(Copy(Valor,1,4),0),StrToIntDef(Copy(Valor,6,2),0),StrToIntDef(Copy(Valor,9,2),0),D) then
  Result:=D else
  Result:=Date;
end;

function MensagemErro(Status: Integer; const Resposta: String): String;
//erro do Inter: {"title":..., "detail":..., "violacoes":[{"razao":..., "propriedade":...}]}.
var
  JSON: TJSONValue;
  Violacoes: TJSONArray;
  Violacao: TJSONValue;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then
    begin
      Result:=Trim(Texto(TJSONObject(JSON),'title')+' '+Texto(TJSONObject(JSON),'detail'));
      if Result='' then Result:=Texto(TJSONObject(JSON),'message');
      Violacoes:=nil;
      if TJSONObject(JSON).FindValue('violacoes') is TJSONArray then
      Violacoes:=TJSONArray(TJSONObject(JSON).FindValue('violacoes'));
      if Assigned(Violacoes) then
      for Violacao in Violacoes do
      if Violacao is TJSONObject then
      Result:=Result+' '+Texto(TJSONObject(Violacao),'propriedade')+': '+Texto(TJSONObject(Violacao),'razao')+'.';
    end;
  finally
    JSON.Free;
  end;
  if Result='' then Result:=Copy(Resposta,1,300);
  Result:='ERRO '+Status.ToString+' DO BANCO INTER. '+Trim(Result);
end;

function MensagemSituacao(const Situacao: String): String;
//situacoes da cobranca no Inter (InterLiquidarBoletos/LiquidacaoInter do Firenet).
begin
  if Situacao='RECEBIDO'         then Result:='BOLETO RECEBIDO.' else
  if Situacao='A_RECEBER'        then Result:='BOLETO AINDA NÃO PAGO.' else
  if Situacao='MARCADO_RECEBIDO' then Result:='BOLETO MARCADO COMO RECEBIDO.' else
  if Situacao='ATRASADO'         then Result:='BOLETO EM ATRASO.' else
  if Situacao='CANCELADO'        then Result:='BOLETO CANCELADO NO BANCO.' else
  if Situacao='EXPIRADO'         then Result:='BOLETO EXPIRADO NO BANCO.' else
  if Situacao='FALHA_EMISSAO'    then Result:='BOLETO COM FALHA NA EMISSÃO.' else
  if Situacao='EM_PROCESSAMENTO' then Result:='BOLETO EM PROCESSAMENTO.' else
  if Situacao='PROTESTO'         then Result:='BOLETO EM PROTESTO.' else
  Result:='STATUS NÃO RECONHECIDO: '+Situacao;
end;

{ TInterAPI }

constructor TInterAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
//le as credenciais da conta e grava o certificado e a chave em arquivos temporarios (o OpenSSL do Indy le de arquivo).
var
  Base: String;
  CRT, KEY: TBytes;
begin
  inherited Create;
  FDM:=DM;
  FConta:=Conta;
  FLog:=Log;

  if not ColunasCertificadoAPI(FDM) then
  raise Exception.Create('A base desta empresa ainda não tem os campos do certificado da API (CON_CERTIFICADOCRT e CON_CERTIFICADOKEY). Atualize o Firenet.');

  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add('select CON_BANCO, CON_CLIENTID, CON_CLIENTSECRET, CON_CERTIFICADOCRT, CON_CERTIFICADOKEY from CONTAS where CON_CODIGO=:codigo');
  FDM.Query1.ParamByName('codigo').AsInteger:=Conta;
  FDM.Query1.Open;
  if FDM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');
  if FDM.Query1.FieldByName('CON_BANCO').AsInteger<>BANCO_INTER then
  raise Exception.Create('Esta conta não é do Banco Inter.');

  FClientID:=Trim(FDM.Query1.FieldByName('CON_CLIENTID').AsString);
  FClientSecret:=Trim(FDM.Query1.FieldByName('CON_CLIENTSECRET').AsString);
  CRT:=FDM.Query1.FieldByName('CON_CERTIFICADOCRT').AsBytes;
  KEY:=FDM.Query1.FieldByName('CON_CERTIFICADOKEY').AsBytes;
  FDM.Query1.Close;

  if (FClientID='') or (FClientSecret='') then
  raise Exception.Create('Informe o Client ID e o Client Secret da integração no cadastro da conta.');
  if (Length(CRT)=0) or (Length(KEY)=0) then
  raise Exception.Create('Envie o certificado (.crt) e a chave (.key) da integração do Banco Inter no cadastro da conta.');

  Base:=TPath.Combine(TPath.GetTempPath,'phill_inter_'+TGUID.NewGuid.ToString.Replace('{','').Replace('}',''));
  FArquivoCRT:=Base+'.crt';
  FArquivoKEY:=Base+'.key';
  TFile.WriteAllBytes(FArquivoCRT,CRT);
  TFile.WriteAllBytes(FArquivoKEY,KEY);
end;

destructor TInterAPI.Destroy;
begin
  if (FArquivoCRT<>'') and FileExists(FArquivoCRT) then DeleteFile(FArquivoCRT);
  if (FArquivoKEY<>'') and FileExists(FArquivoKEY) then DeleteFile(FArquivoKEY);
  inherited;
end;

function TInterAPI.CriarHTTP: TIdHTTP;
//mTLS: o Inter exige o certificado da integracao em todas as chamadas, inclusive na do token.
var SSL: TIdSSLIOHandlerSocketOpenSSL;
begin
  Result:=TIdHTTP.Create(nil);
  SSL:=TIdSSLIOHandlerSocketOpenSSL.Create(Result); //liberado junto com o TIdHTTP.
  SSL.SSLOptions.Method:=sslvTLSv1_2;
  SSL.SSLOptions.SSLVersions:=[sslvTLSv1_2];
  SSL.SSLOptions.Mode:=sslmClient;
  SSL.SSLOptions.VerifyMode:=[];
  SSL.SSLOptions.CertFile:=FArquivoCRT;
  SSL.SSLOptions.KeyFile:=FArquivoKEY;
  Result.IOHandler:=SSL;
  //erro HTTP nao vira excecao: o corpo traz a mensagem do banco.
  Result.HTTPOptions:=Result.HTTPOptions+[hoNoProtocolErrorException, hoWantProtocolErrorContent];
  Result.ConnectTimeout:=15000;
  Result.ReadTimeout:=60000;
  Result.Request.UserAgent:='Phill';
end;

function TInterAPI.Token: String;
var
  Item: TTokenInter;
  HTTP: TIdHTTP;
  Params: TStringList;
  Resposta: TStringStream;
  JSON: TJSONValue;
  Expira: Integer;
begin
  TokensLock.Enter;
  try
    if Tokens.TryGetValue(FClientID,Item) and (Item.Validade>Now) then
    Exit(Item.Token);
  finally
    TokensLock.Leave;
  end;

  HTTP:=CriarHTTP;
  Params:=TStringList.Create;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    Params.Add('client_id='+FClientID);
    Params.Add('client_secret='+FClientSecret);
    Params.Add('scope='+Escopos);
    Params.Add('grant_type=client_credentials');
    HTTP.Request.ContentType:='application/x-www-form-urlencoded';
    try
      HTTP.Post(URLBase+'/oauth/v2/token',Params,Resposta);
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar no Banco Inter. Confira o certificado e a chave da conta. ('+ex.Message+')');
    end;
    FLog.Add('POST /oauth/v2/token -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode<>200 then
    raise Exception.Create('Não foi possível obter o token do Banco Inter. Confira o Client ID e o Client Secret. '+MensagemErro(HTTP.ResponseCode,Resposta.DataString));

    Result:='';
    Expira:=3600;
    JSON:=TJSONObject.ParseJSONValue(Resposta.DataString);
    try
      if JSON is TJSONObject then
      begin
        Result:=Texto(TJSONObject(JSON),'access_token');
        Expira:=Trunc(Numero(TJSONObject(JSON),'expires_in',3600));
      end;
    finally
      JSON.Free;
    end;
    if Result='' then
    raise Exception.Create('O Banco Inter não devolveu o token de acesso.');

    Item.Token:=Result;
    Item.Validade:=Now+(Max(Expira-120,60)/86400); //renova 2 minutos antes de vencer.
    TokensLock.Enter;
    try
      Tokens.AddOrSetValue(FClientID,Item);
    finally
      TokensLock.Leave;
    end;
  finally
    Resposta.Free;
    Params.Free;
    HTTP.Free;
  end;
end;

function TInterAPI.Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
var
  HTTP: TIdHTTP;
  Envio, Resposta: TStringStream;
  Chave: String;
begin
  Chave:=Token;
  HTTP:=CriarHTTP;
  Envio:=nil;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    HTTP.Request.Accept:='application/json';
    HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+Chave;
    if Metodo='GET' then
    HTTP.Get(URLBase+Caminho,Resposta) else
    begin
      Envio:=TStringStream.Create(Corpo,TEncoding.UTF8);
      HTTP.Request.ContentType:='application/json';
      HTTP.Request.CharSet:='utf-8';
      HTTP.Post(URLBase+Caminho,Envio,Resposta);
    end;
    Status:=HTTP.ResponseCode;
    Result:=Resposta.DataString;

    FLog.Add(Metodo+' '+Caminho+' -> '+Status.ToString);
    if Corpo<>'' then FLog.Add('Envio: '+Corpo);
    if Length(Result)>TamanhoLog then
    FLog.Add('Retorno: '+Copy(Result,1,TamanhoLog)+'...') else
    if Result<>'' then
    FLog.Add('Retorno: '+Result);
    FLog.Add('');
  finally
    Envio.Free;
    Resposta.Free;
    HTTP.Free;
  end;
end;

function TInterAPI.AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
begin
  Result:=False;
  FDM.TBBoletos.Close;
  FDM.TBBoletos.ParamByName('codigo').AsInteger:=Codigo;
  FDM.TBBoletos.Open;
  if FDM.TBBoletos.IsEmpty then
  begin
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','','BOLETO NÃO ENCONTRADO.',0));
    Exit;
  end;
  if FDM.TBBoletosBOL_CONTA.Value<>FConta then
  begin
    Resultados.AddElement(ResultadoBoleto(FDM,'','ESTE BOLETO É DE OUTRA CONTA.',0));
    Exit;
  end;
  Result:=True;
end;

function TInterAPI.MontarCobranca: TJSONObject;
//corpo do POST /cobranca/v3/cobrancas com o boleto aberto na TBBoletos (dados do titulo do PngBitBtnRegistrarClick do Firenet).
var
  Pagador, Multa, Mora, Mensagem: TJSONObject;
  Dias, I: Integer;
  Taxa: Extended;
  Instrucao: String;

  procedure Campo(Obj: TJSONObject; const Nome, Valor: String; Tamanho: Integer);
  begin
    if Trim(Valor)<>'' then
    Obj.AddPair(Nome,Copy(Trim(Valor),1,Tamanho));
  end;

  function Valor2(V: Extended): TJSONNumber;
  begin
    Result:=TJSONNumber.Create(RoundTo(V,-2));
  end;

begin
  Result:=TJSONObject.Create;
  Result.AddPair('seuNumero',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('valorNominal',Valor2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  Result.AddPair('dataVencimento',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  //dias depois do vencimento ate a baixa automatica (DataLimitePagto do Firenet). O Inter aceita no maximo 60.
  Dias:=EnsureRange(FDM.TBBoletosBOL_DIASBAIXA.Value,0,60);
  Result.AddPair('numDiasAgenda',TJSONNumber.Create(Dias));

  Pagador:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then
  begin
    Pagador.AddPair('cpfCnpj',SoDigitos(FDM.TBBoletosBOL_CNPJ.Value));
    Pagador.AddPair('tipoPessoa','JURIDICA');
  end else
  begin
    Pagador.AddPair('cpfCnpj',SoDigitos(FDM.TBBoletosBOL_CPF.Value));
    Pagador.AddPair('tipoPessoa','FISICA');
  end;
  Campo(Pagador,'nome',FDM.TBBoletosBOL_NOME.Value,100);
  Campo(Pagador,'endereco',FDM.TBBoletosBOL_ENDERECO.Value,100);
  Campo(Pagador,'numero',FDM.TBBoletosBOL_NUMERO.Value,10);
  Campo(Pagador,'complemento',FDM.TBBoletosBOL_COMPLEMENTO.Value,30);
  Campo(Pagador,'bairro',FDM.TBBoletosBOL_BAIRRO.Value,60);
  Campo(Pagador,'cidade',FDM.TBBoletosBOL_CIDADE.Value,60);
  Campo(Pagador,'uf',FDM.TBBoletosBOL_ESTADO.Value,2);
  Campo(Pagador,'cep',SoDigitos(FDM.TBBoletosBOL_CEP.Value),8);
  Result.AddPair('pagador',Pagador);

  //multa: PERCENTUAL (taxa) ou VALORFIXO (valor), aplicada pelo banco depois do vencimento.
  if FDM.TBBoletosBOL_MULTA.AsExtended>0 then
  begin
    Multa:=nil;
    if FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL' then
    begin
      Multa:=TJSONObject.Create;
      Multa.AddPair('codigo','PERCENTUAL');
      Multa.AddPair('taxa',Valor2(FDM.TBBoletosBOL_MULTA.AsExtended));
    end else
    if FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO' then
    begin
      Multa:=TJSONObject.Create;
      Multa.AddPair('codigo','VALORFIXO');
      Multa.AddPair('valor',Valor2(FDM.TBBoletosBOL_MULTA.AsExtended));
    end;
    if Assigned(Multa) then Result.AddPair('multa',Multa);
  end;

  //mora: o Inter so tem TAXAMENSAL (taxa) e VALORDIA (valor). Taxa diaria vira mensal (x30) e valor mensal vira diario (/30).
  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if Taxa>0 then
  begin
    Mora:=nil;
    if (FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA') then
    begin
      if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Taxa:=Taxa*30;
      Mora:=TJSONObject.Create;
      Mora.AddPair('codigo','TAXAMENSAL');
      Mora.AddPair('taxa',Valor2(Taxa));
    end else
    if (FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL') then
    begin
      if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Taxa:=Taxa/30;
      Mora:=TJSONObject.Create;
      Mora.AddPair('codigo','VALORDIA');
      Mora.AddPair('valor',Valor2(Taxa));
    end;
    if Assigned(Mora) then Result.AddPair('mora',Mora);
  end;

  //instrucoes 1 a 5 viram as linhas da mensagem do boleto (ate 78 caracteres cada).
  Mensagem:=TJSONObject.Create;
  for I:=1 to 5 do
  begin
    Instrucao:=FDM.TBBoletos.FieldByName('BOL_INSTRUCAO'+I.ToString).AsString;
    Campo(Mensagem,'linha'+I.ToString,Instrucao,78);
  end;
  if Mensagem.Count>0 then
  Result.AddPair('mensagem',Mensagem) else
  Mensagem.Free;
end;

procedure TInterAPI.AtualizarPeloDetalhe(Codigo: Integer; Detalhe: TJSONObject);
//AtualizarBoletoPeloDetalheInter do Firenet: grava no boleto em aberto o codigo da solicitacao, o nosso numero, as barras,
//a linha digitavel e o Pix copia e cola que o banco devolveu (so os que vieram preenchidos).
var
  Campos: TStringList;
  Solicitacao, NossoNumero, Barras, Linha, Pix, SQL: String;
  I: Integer;
begin
  Solicitacao:=Texto(Detalhe,'cobranca.codigoSolicitacao');
  NossoNumero:=Texto(Detalhe,'boleto.nossoNumero');
  Barras:=Texto(Detalhe,'boleto.codigoBarras');
  Linha:=Texto(Detalhe,'boleto.linhaDigitavel');
  Pix:=Texto(Detalhe,'pix.pixCopiaECola');

  Campos:=TStringList.Create;
  try
    if Solicitacao<>'' then Campos.Values['BOL_CODIGOSOLICITACAO']:=Solicitacao;
    if NossoNumero<>'' then Campos.Values['BOL_NOSSONUMERO']:=NossoNumero;
    if Barras<>''      then Campos.Values['BOL_CODIGOBARRAS']:=Barras;
    if Linha<>''       then Campos.Values['BOL_LINHADIGITAVEL']:=FormatarLinhaDigitavel(Linha);
    if Pix<>''         then Campos.Values['BOL_QRCODEPIX']:=Pix;
    if Campos.Count=0 then Exit;

    SQL:='';
    for I:=0 to Campos.Count-1 do
    SQL:=SQL+IfThen(SQL<>'',', ','')+Campos.Names[I]+'=:p'+I.ToString;

    //so o boleto em aberto e atualizado (como no Firenet).
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set '+SQL+' where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    for I:=0 to Campos.Count-1 do
    FDM.Query1.ParamByName('p'+I.ToString).AsString:=Campos.ValueFromIndex[I];
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
  finally
    Campos.Free;
  end;
end;

procedure TInterAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnRegistrarClick do Firenet para o Inter. A emissao e assincrona: o banco devolve o codigo da solicitacao e gera
//o boleto e o Pix em seguida. Aqui o detalhe e buscado uma vez; se ainda estiver em processamento, use o Detalhar depois.
var
  Corpo: TJSONObject;
  JSON: TJSONValue;
  Resposta, Solicitacao, Situacao: String;
  Status: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','APENAS BOLETOS EM ABERTO PODEM SER REGISTRADOS.',0));
      Exit;
    end;
    if FDM.TBBoletosBOL_QRCODEPIX.Value<>'' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO JÁ REGISTRADO.',0));
      Exit;
    end;
    if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value<>'' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO JÁ REGISTRADO, MAS PENDENTE DE CONSULTA. USE O DETALHAR.',0));
      Exit;
    end;
    if FDM.TBBoletosBOL_VALORTOTAL.AsExtended<2.5 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','O BANCO INTER NÃO ACEITA BOLETO COM VALOR ABAIXO DE R$ 2,50.',0));
      Exit;
    end;

    Corpo:=MontarCobranca;
    try
      Resposta:=Requisitar('POST','/cobranca/v3/cobrancas',Corpo.ToJSON,Status);
    finally
      Corpo.Free;
    end;
    if (Status<>200) and (Status<>201) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;

    Solicitacao:='';
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      if JSON is TJSONObject then Solicitacao:=Texto(TJSONObject(JSON),'codigoSolicitacao');
    finally
      JSON.Free;
    end;
    if Solicitacao='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','O BANCO NÃO DEVOLVEU O CÓDIGO DA SOLICITAÇÃO. VERIFIQUE O RETORNO DO BANCO.',0));
      Exit;
    end;

    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOSOLICITACAO=:solicitacao where BOL_CODIGO=:codigo');
    FDM.Query1.ParamByName('solicitacao').AsString:=Solicitacao;
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;

    //busca o detalhe para trazer o nosso numero, as barras, a linha digitavel e o Pix.
    Situacao:='EM_PROCESSAMENTO';
    Resposta:=Requisitar('GET','/cobranca/v3/cobrancas/'+Solicitacao,'',Status);
    if Status=200 then
    begin
      JSON:=TJSONObject.ParseJSONValue(Resposta);
      try
        if JSON is TJSONObject then
        begin
          AtualizarPeloDetalhe(Codigo,TJSONObject(JSON));
          Situacao:=Texto(TJSONObject(JSON),'cobranca.situacao');
        end;
      finally
        JSON.Free;
      end;
    end;

    AbrirBoleto(Codigo,Resultados);
    if FDM.TBBoletosBOL_QRCODEPIX.Value<>'' then
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO REGISTRADO COM SUCESSO.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO ENVIADO. O BANCO AINDA ESTÁ PROCESSANDO: USE O DETALHAR DAQUI A POUCO.',0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TInterAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnDetalharClick do Firenet: consulta a cobranca e atualiza o boleto em aberto com o que o banco devolveu.
var
  JSON: TJSONValue;
  Resposta, Situacao, Mensagem: String;
  Status: Integer;
  ValorPago: Extended;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    Resposta:=Requisitar('GET','/cobranca/v3/cobrancas/'+FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value,'',Status);
    if Status<>200 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;

    Situacao:='';
    ValorPago:=0;
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      if JSON is TJSONObject then
      begin
        AtualizarPeloDetalhe(Codigo,TJSONObject(JSON));
        Situacao:=UpperCase(Texto(TJSONObject(JSON),'cobranca.situacao'));
        ValorPago:=Numero(TJSONObject(JSON),'cobranca.valorTotalRecebido');
      end;
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. '+MensagemSituacao(Situacao);
    if (FDM.TBBoletosBOL_STATUS.Value='A') and ((Situacao='RECEBIDO') or (Situacao='MARCADO_RECEBIDO')) then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,ValorPago));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TInterAPI.Cancelar(Codigo: Integer; const Motivo: String; Resultados: TJSONArray);
//PngBitBtnCancelarClick do Firenet (CancelamentoBancoInter): cancela a cobranca no banco. Como no Firenet, o boleto do
//sistema continua como esta; o cancelamento dele e feito no cadastro de boletos.
var
  Corpo: TJSONObject;
  Resposta: String;
  Status: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','APENAS BOLETOS EM ABERTO PODEM SER CANCELADOS.',0));
      Exit;
    end;
    if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    Corpo:=TJSONObject.Create;
    try
      Corpo.AddPair('motivoCancelamento',Copy(Motivo,1,50));
      Resposta:=Requisitar('POST','/cobranca/v3/cobrancas/'+FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value+'/cancelar',Corpo.ToJSON,Status);
    finally
      Corpo.Free;
    end;

    if (Status=200) or (Status=202) or (Status=204) then
    Resultados.AddElement(ResultadoBoleto(FDM,'CANCELADO','BOLETO CANCELADO NO BANCO. SE FOR O CASO, CANCELE TAMBÉM NO CADASTRO DE BOLETOS.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

function TInterAPI.PDF(Codigo: Integer): String;
//PDF da cobranca gerado pelo banco, em base64 (GET /cobrancas/{codigoSolicitacao}/pdf devolve {"pdf": "..."}).
var
  Lixo: TJSONArray;
  JSON: TJSONValue;
  Resposta: String;
  Status: Integer;
begin
  Lixo:=TJSONArray.Create;
  try
    if not AbrirBoleto(Codigo,Lixo) then
    raise Exception.Create(Texto(TJSONObject(Lixo.Items[0]),'MENSAGEM'));
  finally
    Lixo.Free;
  end;
  if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value='' then
  raise Exception.Create('Boleto ainda não registrado no banco.');

  Resposta:=Requisitar('GET','/cobranca/v3/cobrancas/'+FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value+'/pdf','',Status);
  if Status<>200 then
  raise Exception.Create(MensagemErro(Status,Resposta));

  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then Result:=Texto(TJSONObject(JSON),'pdf');
  finally
    JSON.Free;
  end;
  if Result='' then
  raise Exception.Create('O banco não devolveu o PDF do boleto.');
end;

procedure TInterAPI.Liquidar(const TipoData: String; DataInicial, DataFinal: TDate; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//InterLiquidarBoletos do Firenet: pesquisa as cobrancas do periodo no banco e baixa no sistema as recebidas.
//TipoData: CADASTRO (emissao), VENCIMENTO ou PAGAMENTO.
var
  JSON: TJSONValue;
  Lista: TJSONArray;
  Item: TJSONValue;
  Resposta, Caminho, FiltrarPor: String;
  Pagina, TotalPaginas, Status: Integer;
  Ultima: Boolean;
begin
  if TipoData='CADASTRO' then FiltrarPor:='EMISSAO' else
  if TipoData='PAGAMENTO' then FiltrarPor:='PAGAMENTO' else
  FiltrarPor:='VENCIMENTO';

  Pagina:=0;
  repeat
    Caminho:='/cobranca/v3/cobrancas?dataInicial='+FormatDateTime('yyyy-mm-dd',DataInicial)+
             '&dataFinal='+FormatDateTime('yyyy-mm-dd',DataFinal)+
             '&filtrarDataPor='+FiltrarPor+
             '&paginacao.itensPorPagina=1000&paginacao.paginaAtual='+Pagina.ToString;
    Resposta:=Requisitar('GET',Caminho,'',Status);
    if Status<>200 then
    raise Exception.Create(MensagemErro(Status,Resposta));

    TotalPaginas:=1;
    Ultima:=True;
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      if not (JSON is TJSONObject) then
      raise Exception.Create('Retorno inesperado do Banco Inter na pesquisa das cobranças.');

      Lista:=nil;
      if TJSONObject(JSON).FindValue('cobrancas') is TJSONArray then
      Lista:=TJSONArray(TJSONObject(JSON).FindValue('cobrancas'));
      if Assigned(Lista) then
      for Item in Lista do
      if Item is TJSONObject then
      LiquidarItem(TJSONObject(Item),Vendedor,Apelido,Resultados);

      TotalPaginas:=Trunc(Numero(TJSONObject(JSON),'totalPaginas',1));
      Ultima:=Logico(TJSONObject(JSON),'ultimaPagina',Pagina+1>=TotalPaginas);
    finally
      JSON.Free;
    end;
    Inc(Pagina);
  until Ultima or (Pagina>=TotalPaginas) or (Pagina>=100);
end;

procedure TInterAPI.LiquidarItem(Item: TJSONObject; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//um item da pesquisa: {"cobranca": {...}, "boleto": {...}, "pix": {...}}.
var
  Solicitacao, Situacao: String;
  Codigo: Integer;
  ValorPago: Extended;
begin
  Solicitacao:=Texto(Item,'cobranca.codigoSolicitacao');
  Situacao:=UpperCase(Texto(Item,'cobranca.situacao'));
  ValorPago:=Numero(Item,'cobranca.valorTotalRecebido');
  try
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('select BOL_CODIGO from BOLETOS where BOL_CODIGOSOLICITACAO=:solicitacao');
    FDM.Query1.ParamByName('solicitacao').AsString:=Solicitacao;
    FDM.Query1.Open;
    Codigo:=FDM.Query1.Fields[0].AsInteger;
    FDM.Query1.Close;

    if (Solicitacao='') or (Codigo=0) then
    begin
      Resultados.AddElement(ResultadoAPI(StrToIntDef(Texto(Item,'cobranca.seuNumero'),0),0,Texto(Item,'cobranca.pagador.nome'),'',
        Situacao,'BOLETO REGISTRADO NO BANCO MAS NÃO ENCONTRADO NO SISTEMA.',ValorPago));
      Exit;
    end;

    //completa o nosso numero, as barras, a linha digitavel e o Pix, se ainda faltarem.
    AtualizarPeloDetalhe(Codigo,Item);

    FDM.TBBoletos.Close;
    FDM.TBBoletos.ParamByName('codigo').AsInteger:=Codigo;
    FDM.TBBoletos.Open;

    if (FDM.TBBoletosBOL_STATUS.Value='B') or (FDM.TBBoletosBOL_STATUS.Value='C') then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO JÁ ESTÁ BAIXADO OU CANCELADO NO SISTEMA.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;

    if (Situacao='RECEBIDO') or (Situacao='MARCADO_RECEBIDO') then
    begin
      try
        BaixarBoleto(FDM,Codigo,DataISO(Texto(Item,'cobranca.dataSituacao')),ValorPago,Vendedor,Apelido);
        FDM.TBBoletos.Close;
        FDM.TBBoletos.ParamByName('codigo').AsInteger:=Codigo;
        FDM.TBBoletos.Open;
        Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO BAIXADO COM SUCESSO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      except on ex:Exception do
        Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO PAGO NO BANCO, MAS NÃO FOI BAIXADO: '+UpperCase(ex.Message),ValorPago));
      end;
      Exit;
    end;

    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,MensagemSituacao(Situacao),ValorPago));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(0,0,Texto(Item,'cobranca.pagador.nome'),'',Situacao,UpperCase(ex.Message),ValorPago));
  end;
end;

initialization
  Tokens:=TDictionary<String,TTokenInter>.Create;
  TokensLock:=TCriticalSection.Create;

finalization
  FreeAndNil(Tokens);
  FreeAndNil(TokensLock);

end.
