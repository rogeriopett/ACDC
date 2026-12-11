//Atualizacoes:
//2026.12.01 - Criada: API de cobranca v2 do Banco do Brasil (api.bb.com.br/cobrancas/v2) sem o ACBr: Indy + OpenSSL.
//             Autenticacao OAuth client_credentials (Basic com CON_CLIENTID/CON_CLIENTSECRET) e a chave do aplicativo
//             (gw-dev-app-key = CON_KEYUSER). O certificado (CON_CERTIFICADOCRT/CON_CERTIFICADOKEY) e opcional: se a conta tiver,
//             vai junto (mTLS). Port do FormBoletosAPIRegistro do Firenet (ConfigurarBancoBrasil, LiquidacaoBancoDoBrasil e
//             CancelamentoBancoDoBrasil), com os campos do ACBrBoletoW_BancoBrasil_API/ACBrBoletoRet_BancoBrasil_API:
//             registrar, detalhar (com o Pix, se faltar), baixar no banco e liquidar (consulta de cada boleto marcado).
//##############################################################################
// Notas para os testes:                                                     //
//  - Conta: CON_CLIENTID/CON_CLIENTSECRET, CON_KEYUSER = gw-dev-app-key,     //
//    CON_CONVENIO com 7 digitos, CON_MODALIDADE = variacao da carteira.      //
//    Certificado opcional.                                                   //
//  - numeroTituloCliente = '000' + os 17 digitos do BOL_NOSSONUMERO.         //
//  - Conferir no primeiro teste o ambiente (producao) e se o BB exige o      //
//    certificado na conta do cliente.                                        //
//  - Sem PDF (o BB nao gera pela API).                                       //
//##############################################################################
unit BoletosAPIBB;

interface

uses System.SysUtils, System.Classes, System.JSON, IdHTTP, DataModFirenet;

type
  TBBAPI = class
  private
    FDM: TDMFirenet;
    FConta: Integer;
    FClientID, FClientSecret, FChaveApp: String;
    FConvenio: Int64;          //CON_CONVENIO (7 digitos).
    FVariacao: Integer;        //CON_MODALIDADE (variacao da carteira).
    FArquivoCRT, FArquivoKEY: String;
    FLog: TStrings;
    function CriarHTTP: TIdHTTP;
    function Token: String;
    function Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
    function AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
    function NossoNumeroAPI: String;
    function MontarBoleto: TJSONObject;
    function ConsultarDetalhe(out Detalhe: TJSONObject; out Mensagem: String): Boolean;
    function BuscarPix: String;
    procedure GravarPix(Codigo: Integer; const Pix: String);
    procedure AtualizarBarras(Codigo: Integer; const Barras, Linha: String);
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    destructor Destroy; override;
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray);
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray);
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray);
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
  end;

const
  BANCO_BB=1;

implementation
uses System.IOUtils, System.Math, System.StrUtils, System.SyncObjs, System.Generics.Collections, System.NetEncoding,
  IdSSLOpenSSL, BoletosComum;

const
  URLBase='https://api.bb.com.br/cobrancas/v2'; //homologacao: https://api.hm.bb.com.br/cobrancas/v2
  URLToken='https://oauth.bb.com.br/oauth/token';
  Escopos='cobrancas.boletos-info cobrancas.boletos-requisicao'; //os mesmos do ConfigurarBancoBrasil do Firenet.
  TamanhoLog=4000;

type
  TTokenBB=record
    Token: String;
    Validade: TDateTime;
  end;

var
  //token guardado por client_id ate perto de vencer.
  Tokens: TDictionary<String,TTokenBB>;
  TokensLock: TCriticalSection;

function Texto(Obj: TJSONObject; const Caminho: String): String;
//valor pelo caminho (ex.: 'qrCode.emv'); vazio se nao existir ou vier null.
var V: TJSONValue;
begin
  Result:='';
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if Assigned(V) and not (V is TJSONNull) and not (V is TJSONObject) and not (V is TJSONArray) then
  Result:=V.Value;
end;

function Numero(Obj: TJSONObject; const Caminho: String): Extended;
var V: TJSONValue;
begin
  Result:=0;
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if V is TJSONNumber then Result:=TJSONNumber(V).AsDouble else
  if V is TJSONString then Result:=StrToFloatDef(V.Value,0,TFormatSettings.Invariant);
end;

function DataBB(const Valor: String): TDate;
//dd.mm.aaaa (formato do BB). Invalida = 0.
var D: TDateTime;
begin
  if TryEncodeDate(StrToIntDef(Copy(Valor,7,4),0),StrToIntDef(Copy(Valor,4,2),0),StrToIntDef(Copy(Valor,1,2),0),D) then
  Result:=D else
  Result:=0;
end;

function DataAPI(D: TDate): String;
begin
  Result:=FormatDateTime('dd"."mm"."yyyy',D);
end;

function MensagemErro(Status: Integer; const Resposta: String): String;
//erro do BB: {"erros":[{"codigo","mensagem","ocorrencia"}]} ou {"erros":[{"codigoMensagem","textoMensagem"}]},
//{"errors":[{"code","message"}]} ou {"error","message","statusCode"}; do token: {"error","error_description"}.
var
  JSON: TJSONValue;
  Lista: TJSONValue;
  Item: TJSONValue;
  Msg: String;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then
    begin
      Lista:=TJSONObject(JSON).FindValue('erros');
      if Lista is TJSONArray then
      for Item in TJSONArray(Lista) do
      if Item is TJSONObject then
      begin
        Msg:=Texto(TJSONObject(Item),'mensagem');
        if Msg='' then Msg:=Texto(TJSONObject(Item),'textoMensagem');
        if Texto(TJSONObject(Item),'ocorrencia')<>'' then Msg:=Msg+' ('+Texto(TJSONObject(Item),'ocorrencia')+')';
        Result:=Trim(Result+' '+Msg+'.');
      end;
      Lista:=TJSONObject(JSON).FindValue('errors');
      if Lista is TJSONArray then
      for Item in TJSONArray(Lista) do
      if Item is TJSONObject then
      Result:=Trim(Result+' '+Texto(TJSONObject(Item),'message')+'.');
      if Result='' then Result:=Texto(TJSONObject(JSON),'message');
      if Result='' then Result:=Trim(Texto(TJSONObject(JSON),'error')+' '+Texto(TJSONObject(JSON),'error_description'));
    end;
  finally
    JSON.Free;
  end;
  if Result='' then Result:=Copy(Resposta,1,300);
  Result:='ERRO '+Status.ToString+' DO BANCO DO BRASIL. '+Trim(Result);
end;

function SituacaoBB(Codigo: Integer): String;
//codigoEstadoTituloCobranca (ACBrBoletoRet_BancoBrasil_API).
begin
  case Codigo of
    1:  Result:='NORMAL';
    2:  Result:='MOVIMENTO CARTORIO';
    3:  Result:='EM CARTORIO';
    4:  Result:='TITULO COM OCORRENCIA DE CARTORIO';
    5:  Result:='PROTESTADO ELETRONICO';
    6:  Result:='LIQUIDADO';
    7:  Result:='BAIXADO';
    8:  Result:='TITULO COM PENDENCIA DE CARTORIO';
    9:  Result:='TITULO PROTESTADO MANUAL';
    10: Result:='TITULO BAIXADO/PAGO EM CARTORIO';
    11: Result:='TITULO LIQUIDADO/PROTESTADO';
    12: Result:='TITULO LIQUID/PGCRTO';
    13: Result:='TITULO PROTESTADO AGUARDANDO BAIXA';
    14: Result:='TITULO EM LIQUIDACAO';
    15: Result:='TITULO AGENDADO';
    16: Result:='TITULO CREDITADO';
    17: Result:='PAGO EM CHEQUE - AGUARD.LIQUIDACAO';
    18: Result:='PAGO PARCIALMENTE';
    19: Result:='PAGO PARCIALMENTE CREDITADO';
    21: Result:='TITULO AGENDADO COMPE';
    80: Result:='EM PROCESSAMENTO';
  else
    Result:='SITUACAO '+Codigo.ToString;
  end;
end;

{ TBBAPI }

constructor TBBAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
//le as credenciais da conta. O certificado, se houver, e gravado em arquivos temporarios (o OpenSSL do Indy le de arquivo).
var
  Base, SQL, Convenio: String;
  CRT, KEY: TBytes;
  TemColunas: Boolean;
begin
  inherited Create;
  FDM:=DM;
  FConta:=Conta;
  FLog:=Log;

  TemColunas:=ColunasCertificadoAPI(FDM);
  SQL:='select CON_BANCO, CON_CLIENTID, CON_CLIENTSECRET, CON_KEYUSER, CON_CONVENIO, CON_MODALIDADE';
  if TemColunas then SQL:=SQL+', CON_CERTIFICADOCRT, CON_CERTIFICADOKEY';
  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add(SQL+' from CONTAS where CON_CODIGO=:codigo');
  FDM.Query1.ParamByName('codigo').AsInteger:=Conta;
  FDM.Query1.Open;
  if FDM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');
  if FDM.Query1.FieldByName('CON_BANCO').AsInteger<>BANCO_BB then
  raise Exception.Create('Esta conta não é do Banco do Brasil.');

  FClientID:=Trim(FDM.Query1.FieldByName('CON_CLIENTID').AsString);
  FClientSecret:=Trim(FDM.Query1.FieldByName('CON_CLIENTSECRET').AsString);
  FChaveApp:=Trim(FDM.Query1.FieldByName('CON_KEYUSER').AsString);
  Convenio:=SoDigitos(FDM.Query1.FieldByName('CON_CONVENIO').AsString);
  FConvenio:=StrToInt64Def(Convenio,0);
  FVariacao:=FDM.Query1.FieldByName('CON_MODALIDADE').AsInteger;
  if TemColunas then
  begin
    CRT:=FDM.Query1.FieldByName('CON_CERTIFICADOCRT').AsBytes;
    KEY:=FDM.Query1.FieldByName('CON_CERTIFICADOKEY').AsBytes;
  end;
  FDM.Query1.Close;

  if (FClientID='') or (FClientSecret='') then
  raise Exception.Create('Informe o Client ID e o Client Secret da aplicação do Banco do Brasil no cadastro da conta.');
  if FChaveApp='' then
  raise Exception.Create('Informe a chave do aplicativo do Banco do Brasil (gw-dev-app-key) no campo Key User do cadastro da conta.');
  if Length(Convenio)<>7 then
  raise Exception.Create('A API do Banco do Brasil exige o convênio de 7 dígitos no cadastro da conta.');

  if (Length(CRT)>0) and (Length(KEY)>0) then
  begin
    Base:=TPath.Combine(TPath.GetTempPath,'phill_bb_'+TGUID.NewGuid.ToString.Replace('{','').Replace('}',''));
    FArquivoCRT:=Base+'.crt';
    FArquivoKEY:=Base+'.key';
    TFile.WriteAllBytes(FArquivoCRT,CRT);
    TFile.WriteAllBytes(FArquivoKEY,KEY);
  end;
end;

destructor TBBAPI.Destroy;
begin
  if (FArquivoCRT<>'') and FileExists(FArquivoCRT) then DeleteFile(FArquivoCRT);
  if (FArquivoKEY<>'') and FileExists(FArquivoKEY) then DeleteFile(FArquivoKEY);
  inherited;
end;

function TBBAPI.CriarHTTP: TIdHTTP;
var SSL: TIdSSLIOHandlerSocketOpenSSL;
begin
  Result:=TIdHTTP.Create(nil);
  SSL:=TIdSSLIOHandlerSocketOpenSSL.Create(Result); //liberado junto com o TIdHTTP.
  SSL.SSLOptions.Method:=sslvTLSv1_2;
  SSL.SSLOptions.SSLVersions:=[sslvTLSv1_2];
  SSL.SSLOptions.Mode:=sslmClient;
  SSL.SSLOptions.VerifyMode:=[];
  if FArquivoCRT<>'' then
  begin
    SSL.SSLOptions.CertFile:=FArquivoCRT;
    SSL.SSLOptions.KeyFile:=FArquivoKEY;
  end;
  Result.IOHandler:=SSL;
  //erro HTTP nao vira excecao: o corpo traz a mensagem do banco.
  Result.HTTPOptions:=Result.HTTPOptions+[hoNoProtocolErrorException, hoWantProtocolErrorContent];
  Result.ConnectTimeout:=15000;
  Result.ReadTimeout:=60000;
  Result.Request.UserAgent:='Phill';
end;

function TBBAPI.Token: String;
//client_credentials com o client_id e o client_secret em Basic (OAuth do ACBrBoletoWS.Rest).
var
  Item: TTokenBB;
  HTTP: TIdHTTP;
  Params: TStringList;
  Resposta: TStringStream;
  JSON: TJSONValue;
  Expira: Integer;
  Base64: TBase64Encoding;
  Basic: String;
begin
  TokensLock.Enter;
  try
    if Tokens.TryGetValue(FClientID,Item) and (Item.Validade>Now) then
    Exit(Item.Token);
  finally
    TokensLock.Leave;
  end;

  Base64:=TBase64Encoding.Create(0); //sem quebra de linha: o client_secret do BB e longo.
  try
    Basic:=Base64.Encode(FClientID+':'+FClientSecret);
  finally
    Base64.Free;
  end;

  HTTP:=CriarHTTP;
  Params:=TStringList.Create;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    Params.Add('grant_type=client_credentials');
    Params.Add('scope='+Escopos);
    HTTP.Request.ContentType:='application/x-www-form-urlencoded';
    HTTP.Request.CustomHeaders.Values['Authorization']:='Basic '+Basic;
    try
      HTTP.Post(URLToken,Params,Resposta);
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar no Banco do Brasil. ('+ex.Message+')');
    end;
    FLog.Add('POST token -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode<>200 then
    raise Exception.Create('Não foi possível obter o token do Banco do Brasil. Confira o Client ID e o Client Secret. '+MensagemErro(HTTP.ResponseCode,Resposta.DataString));

    Result:='';
    Expira:=600;
    JSON:=TJSONObject.ParseJSONValue(Resposta.DataString);
    try
      if JSON is TJSONObject then
      begin
        Result:=Texto(TJSONObject(JSON),'access_token');
        Expira:=StrToIntDef(Texto(TJSONObject(JSON),'expires_in'),600);
      end;
    finally
      JSON.Free;
    end;
    if Result='' then
    raise Exception.Create('O Banco do Brasil não devolveu o token de acesso.');

    Item.Token:=Result;
    Item.Validade:=Now+(Max(Expira-60,30)/86400); //renova 1 minuto antes de vencer.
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

function TBBAPI.Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
//toda chamada leva a chave do aplicativo na URL (gw-dev-app-key), como o DefinirURL do ACBr.
var
  HTTP: TIdHTTP;
  Envio, Resposta: TStringStream;
  Chave, URL: String;
begin
  Chave:=Token;
  URL:=Caminho+IfThen(Pos('?',Caminho)>0,'&','?')+'gw-dev-app-key='+FChaveApp;
  HTTP:=CriarHTTP;
  Envio:=nil;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    HTTP.Request.Accept:='application/json';
    HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+Chave;
    if Metodo='GET' then
    HTTP.Get(URLBase+URL,Resposta) else
    begin
      Envio:=TStringStream.Create(Corpo,TEncoding.UTF8);
      HTTP.Request.ContentType:='application/json';
      HTTP.Request.CharSet:='utf-8';
      HTTP.Post(URLBase+URL,Envio,Resposta);
    end;
    Status:=HTTP.ResponseCode;
    Result:=Resposta.DataString;

    FLog.Add(Metodo+' '+Caminho+' -> '+Status.ToString); //sem a chave do aplicativo no log.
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

function TBBAPI.AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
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

function TBBAPI.NossoNumeroAPI: String;
//o BOL_NOSSONUMERO do BB com convenio de 7 digitos (PrepararBoleto) tem 17 digitos: convenio (7) + numero (10).
//A API usa '000' + esses 17 (numeroTituloCliente, MontarCampoNossoNumero do ACBr).
var NossoNumero: String;
begin
  NossoNumero:=SoDigitos(FDM.TBBoletosBOL_NOSSONUMERO.Value);
  if Length(NossoNumero)<>17 then
  raise Exception.Create('Boleto sem o nosso número de 17 dígitos (convênio de 7 dígitos). Confira o convênio da conta e grave o boleto de novo.');
  Result:='000'+NossoNumero;
end;

function TBBAPI.MontarBoleto: TJSONObject;
//corpo do POST /boletos com o boleto aberto na TBBoletos (dados do titulo do PngBitBtnRegistrarClick do Firenet, montados
//como o RequisicaoJson do ACBrBoletoW_BancoBrasil_API).
var
  Pagador, Juros, Multa: TJSONObject;
  Dias: Integer;
  Taxa: Extended;
  Especie, Mensagem, Documento: String;

  function Valor2(V: Extended): TJSONNumber;
  begin
    Result:=TJSONNumber.Create(RoundTo(V,-2));
  end;

begin
  Result:=TJSONObject.Create;
  Result.AddPair('numeroConvenio',TJSONNumber.Create(FConvenio));
  Result.AddPair('numeroCarteira',TJSONNumber.Create(FDM.TBBoletosBOL_CARTEIRACOD.Value));
  Result.AddPair('numeroVariacaoCarteira',TJSONNumber.Create(FVariacao));
  Result.AddPair('codigoModalidade',TJSONNumber.Create(1)); //1 = simples.
  if FDM.TBBoletosBOL_DTCADASTRO.IsNull then
  Result.AddPair('dataEmissao',DataAPI(Date)) else
  Result.AddPair('dataEmissao',DataAPI(FDM.TBBoletosBOL_DTCADASTRO.Value));
  Result.AddPair('dataVencimento',DataAPI(FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Result.AddPair('valorOriginal',Valor2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  Result.AddPair('valorAbatimento',TJSONNumber.Create(0));

  //protesto: dias uteis de 3 a 5; dias corridos de 6 a 29, 35, 40 ou 45 (regra do BB, conferida pelo ACBr).
  Dias:=0;
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  begin
    Dias:=Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value);
    if FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS' then
    begin
      if (Dias<3) or (Dias>5) then
      raise Exception.Create('Protesto em dias úteis no Banco do Brasil: de 3 a 5 dias depois do vencimento.');
    end else
    if not (((Dias>=6) and (Dias<=29)) or (Dias=35) or (Dias=40) or (Dias=45)) then
    raise Exception.Create('Protesto em dias corridos no Banco do Brasil: de 6 a 29, 35, 40 ou 45 dias depois do vencimento.');
  end;
  Result.AddPair('quantidadeDiasProtesto',TJSONNumber.Create(Dias));

  Result.AddPair('codigoAceite',IfThen(FDM.TBBoletosBOL_ACEITE.Value='A','A','N'));
  //especie: 02 = DM (duplicata mercantil), 03 = DMI (duplicata mercantil por indicacao), como no Firenet.
  Especie:='DM';
  if Copy(FDM.TBBoletosBOL_ESPECIEDOC.Value,1,2)='03' then Especie:='DMI';
  Result.AddPair('codigoTipoTitulo',TJSONNumber.Create(System.Math.IfThen(Especie='DMI',3,2)));
  Result.AddPair('descricaoTipoTitulo',Especie);
  Result.AddPair('indicadorPermissaoRecebimentoParcial','N');
  Result.AddPair('campoUtilizacaoBeneficiario',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('numeroTituloBeneficiario',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('numeroTituloCliente',NossoNumeroAPI);

  //mensagem do boleto: instrucoes 1 e 2 (Mensagem do titulo no Firenet), ate 30 caracteres.
  Mensagem:=Trim(Trim(FDM.TBBoletosBOL_INSTRUCAO1.Value)+' '+Trim(FDM.TBBoletosBOL_INSTRUCAO2.Value));
  if Mensagem<>'' then
  Result.AddPair('mensagemBloquetoOcorrencia',UpperCase(Copy(Mensagem,1,30)));

  //desconto nao vai para o banco (como no Firenet).

  //juros de mora: 1 = valor por dia, 2 = taxa mensal. Taxa diaria vira mensal (x30) e valor mensal vira diario (/30).
  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if Taxa>0 then
  begin
    Juros:=nil;
    if (FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA') then
    begin
      if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Taxa:=Taxa*30;
      Juros:=TJSONObject.Create;
      Juros.AddPair('tipo',TJSONNumber.Create(2));
      Juros.AddPair('porcentagem',Valor2(Taxa));
    end else
    if (FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL') then
    begin
      if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Taxa:=Taxa/30;
      Juros:=TJSONObject.Create;
      Juros.AddPair('tipo',TJSONNumber.Create(1));
      Juros.AddPair('valor',Valor2(Taxa));
    end;
    if Assigned(Juros) then Result.AddPair('jurosMora',Juros);
  end;

  //multa: 1 = valor fixo, 2 = percentual, a partir do dia seguinte ao vencimento (DataMulta do Firenet).
  if (FDM.TBBoletosBOL_MULTA.AsExtended>0) and ((FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') or (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO')) then
  begin
    Multa:=TJSONObject.Create;
    if FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO' then
    begin
      Multa.AddPair('tipo',TJSONNumber.Create(1));
      Multa.AddPair('data',DataAPI(FDM.TBBoletosBOL_DTVENCIMENTO.Value+1));
      Multa.AddPair('valor',Valor2(FDM.TBBoletosBOL_MULTA.AsExtended));
    end else
    begin
      Multa.AddPair('tipo',TJSONNumber.Create(2));
      Multa.AddPair('data',DataAPI(FDM.TBBoletosBOL_DTVENCIMENTO.Value+1));
      Multa.AddPair('porcentagem',Valor2(FDM.TBBoletosBOL_MULTA.AsExtended));
    end;
    Result.AddPair('multa',Multa);
  end;

  Pagador:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then
  begin
    Documento:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value);
    Pagador.AddPair('tipoInscricao',TJSONNumber.Create(2));
  end else
  begin
    Documento:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
    Pagador.AddPair('tipoInscricao',TJSONNumber.Create(1));
  end;
  Pagador.AddPair('numeroInscricao',Documento);
  Pagador.AddPair('nome',Copy(Trim(FDM.TBBoletosBOL_NOME.Value),1,60));
  Pagador.AddPair('endereco',Copy(Trim(Trim(FDM.TBBoletosBOL_ENDERECO.Value)+' '+Trim(FDM.TBBoletosBOL_NUMERO.Value)),1,60));
  Pagador.AddPair('cep',TJSONNumber.Create(StrToInt64Def(SoDigitos(FDM.TBBoletosBOL_CEP.Value),0)));
  Pagador.AddPair('cidade',Copy(Trim(FDM.TBBoletosBOL_CIDADE.Value),1,20));
  Pagador.AddPair('bairro',Copy(Trim(FDM.TBBoletosBOL_BAIRRO.Value),1,20));
  Pagador.AddPair('uf',Copy(Trim(FDM.TBBoletosBOL_ESTADO.Value),1,2));
  Result.AddPair('pagador',Pagador);

  Result.AddPair('indicadorPix','S'); //boleto com Pix (IndicadorPix do Firenet).
end;

function TBBAPI.ConsultarDetalhe(out Detalhe: TJSONObject; out Mensagem: String): Boolean;
//GET /boletos/{numeroTituloCliente}?numeroConvenio do boleto aberto na TBBoletos (tpConsultaDetalhe do ACBr).
var
  JSON: TJSONValue;
  Resposta: String;
  Status: Integer;
begin
  Result:=False;
  Detalhe:=nil;
  Mensagem:='';
  Resposta:=Requisitar('GET','/boletos/'+NossoNumeroAPI+'?numeroConvenio='+FConvenio.ToString,'',Status);
  if Status<>200 then
  begin
    Mensagem:=MensagemErro(Status,Resposta);
    Exit;
  end;
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  if not (JSON is TJSONObject) then
  begin
    JSON.Free;
    Mensagem:='RETORNO INESPERADO DO BANCO DO BRASIL. VERIFIQUE O RETORNO DO BANCO.';
    Exit;
  end;
  Detalhe:=TJSONObject(JSON);
  Result:=True;
end;

function TBBAPI.BuscarPix: String;
//GET /boletos/{numeroTituloCliente}/pix (tpPIXConsultar do ACBr): o detalhe do boleto nao traz o Pix.
var
  JSON: TJSONValue;
  Resposta: String;
  Status: Integer;
begin
  Result:='';
  Resposta:=Requisitar('GET','/boletos/'+NossoNumeroAPI+'/pix?numeroConvenio='+FConvenio.ToString,'',Status);
  if Status<>200 then Exit;
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then Result:=Texto(TJSONObject(JSON),'qrCode.emv');
  finally
    JSON.Free;
  end;
end;

procedure TBBAPI.GravarPix(Codigo: Integer; const Pix: String);
//o Pix copia e cola marca o boleto como registrado (como no Firenet).
begin
  if Pix='' then Exit;
  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add('update BOLETOS set BOL_QRCODEPIX=:pix where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
  FDM.Query1.ParamByName('pix').AsString:=Pix;
  FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  FDM.Query1.ExecSQL;
end;

procedure TBBAPI.AtualizarBarras(Codigo: Integer; const Barras, Linha: String);
//se o banco devolveu barras e linha digitavel diferentes das calculadas, grava as do banco.
var B, L: String;
begin
  B:=SoDigitos(Barras);
  L:=SoDigitos(Linha);
  if (Length(B)<>44) or (Length(L)<>47) or (B=SoDigitos(FDM.TBBoletosBOL_CODIGOBARRAS.Value)) then Exit;
  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOBARRAS=:barras, BOL_LINHADIGITAVEL=:linha where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
  FDM.Query1.ParamByName('barras').AsString:=B;
  FDM.Query1.ParamByName('linha').AsString:=FormatarLinhaDigitavel(L);
  FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  FDM.Query1.ExecSQL;
  FLog.Add('Boleto '+Codigo.ToString+': código de barras e linha digitável atualizados com os do banco.');
  FLog.Add('');
end;

procedure TBBAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnRegistrarClick do Firenet para o BB. O nosso numero vai junto; o banco devolve barras, linha digitavel e Pix.
var
  Corpo: TJSONObject;
  JSON: TJSONValue;
  Resposta: String;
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

    Corpo:=MontarBoleto;
    try
      Resposta:=Requisitar('POST','/boletos',Corpo.ToJSON,Status);
    finally
      Corpo.Free;
    end;
    if (Status<>200) and (Status<>201) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;

    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      if JSON is TJSONObject then
      begin
        GravarPix(Codigo,Texto(TJSONObject(JSON),'qrCode.emv'));
        AtualizarBarras(Codigo,Texto(TJSONObject(JSON),'codigoBarraNumerico'),Texto(TJSONObject(JSON),'linhaDigitavel'));
      end;
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    if FDM.TBBoletosBOL_QRCODEPIX.Value<>'' then
    Resultados.AddElement(ResultadoBoleto(FDM,'NORMAL','BOLETO REGISTRADO COM SUCESSO.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'NORMAL','BOLETO REGISTRADO, MAS O BANCO NÃO DEVOLVEU O PIX. USE O DETALHAR.',0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TBBAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnDetalharClick do Firenet: consulta o boleto no banco. Se o boleto ainda nao tem o Pix, busca no /pix.
var
  Detalhe: TJSONObject;
  Situacao, Mensagem: String;
  Estado: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if not ConsultarDetalhe(Detalhe,Mensagem) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      Estado:=StrToIntDef(Texto(Detalhe,'codigoEstadoTituloCobranca'),0);
      Situacao:=SituacaoBB(Estado);
      AtualizarBarras(Codigo,Texto(Detalhe,'textoCodigoBarrasTituloCobranca'),Texto(Detalhe,'codigoLinhaDigitavel'));
    finally
      Detalhe.Free;
    end;

    if (FDM.TBBoletosBOL_QRCODEPIX.Value='') and (FDM.TBBoletosBOL_STATUS.Value='A') then
    GravarPix(Codigo,BuscarPix);

    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and (Estado=6) then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TBBAPI.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnCancelarClick do Firenet (tpBaixa/CancelamentoBancoDoBrasil): POST /boletos/{id}/baixar. Como no Firenet, o
//boleto do sistema continua como esta; o cancelamento dele e feito no cadastro de boletos.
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
    if FDM.TBBoletosBOL_QRCODEPIX.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    Corpo:=TJSONObject.Create;
    try
      Corpo.AddPair('numeroConvenio',TJSONNumber.Create(FConvenio));
      Resposta:=Requisitar('POST','/boletos/'+NossoNumeroAPI+'/baixar',Corpo.ToJSON,Status);
    finally
      Corpo.Free;
    end;

    if (Status>=200) and (Status<300) then
    Resultados.AddElement(ResultadoBoleto(FDM,'BAIXADO','BOLETO BAIXADO NO BANCO. SE FOR O CASO, CANCELE TAMBÉM NO CADASTRO DE BOLETOS.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TBBAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//PngBitBtnBaixarClick + LiquidacaoBancoDoBrasil do Firenet: consulta o boleto marcado e, se estiver liquidado
//(codigoEstadoTituloCobranca 6), baixa no sistema com a data do recebimento e o valor pago pelo sacado.
var
  Detalhe: TJSONObject;
  Situacao, Mensagem: String;
  Estado: Integer;
  DataPagamento: TDate;
  ValorPago: Extended;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if FDM.TBBoletosBOL_QRCODEPIX.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    if not ConsultarDetalhe(Detalhe,Mensagem) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      Estado:=StrToIntDef(Texto(Detalhe,'codigoEstadoTituloCobranca'),0);
      Situacao:=SituacaoBB(Estado);
      DataPagamento:=DataBB(Texto(Detalhe,'dataRecebimentoTitulo'));
      ValorPago:=Numero(Detalhe,'valorPagoSacado');
    finally
      Detalhe.Free;
    end;

    if Estado=7 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO FOI BAIXADO NO BANCO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;
    if Estado<>6 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO AINDA NÃO FOI PAGO. ('+Situacao+')',0));
      Exit;
    end;

    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO JÁ ESTÁ BAIXADO OU CANCELADO NO SISTEMA.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;

    if DataPagamento=0 then DataPagamento:=Date;
    try
      //valor pago zero (nao veio na consulta) = valor total do boleto (BaixarBoleto).
      BaixarBoleto(FDM,Codigo,DataPagamento,ValorPago,Vendedor,Apelido);
      AbrirBoleto(Codigo,Resultados);
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO BAIXADO COM SUCESSO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
    except on ex:Exception do
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO PAGO NO BANCO, MAS NÃO FOI BAIXADO: '+UpperCase(ex.Message),ValorPago));
    end;

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

initialization
  Tokens:=TDictionary<String,TTokenBB>.Create;
  TokensLock:=TCriticalSection.Create;

finalization
  FreeAndNil(Tokens);
  FreeAndNil(TokensLock);

end.
