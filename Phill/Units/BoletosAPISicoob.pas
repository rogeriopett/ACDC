//Atualizacoes:
//2026.12.01 - Criada: API de cobranca bancaria v3 do Sicoob sem o ACBr: Indy + OpenSSL, com o certificado A1 da empresa em PEM
//             (CON_CERTIFICADOCRT/CON_CERTIFICADOKEY) gravado em arquivos temporarios so durante a requisicao.
//             Port do FormBoletosAPIRegistro do Firenet (ConfigurarBancoSicoob, LiquidacaoSicoob e CancelamentoSicoob), com os
//             campos do ACBrBoletoW_Sicoob_V3/ACBrBoletoRet_Sicoob_V3: registrar, detalhar, baixar no banco e liquidar (consulta
//             de cada boleto marcado), mais o PDF (segunda via).
//##############################################################################
// Notas para os testes:                                                     //
//  - Conta: CON_CLIENTID, CON_CEDENTE + CON_CEDENTEDIGITO (numeroCliente),   //
//    CON_MODALIDADE e o certificado A1 da empresa em PEM (obrigatorio).      //
//  - Nosso numero da API = os 8 ultimos digitos do BOL_NOSSONUMERO.          //
//  - O PDF (segunda via, /boletos/segunda-via?...&gerarPdf=true) nao existia //
//    no Firenet: conferir o endpoint no primeiro teste.                      //
//  - Liquidacao: listaHistorico, tipoHistorico 6, valor depois do "R$".      //
//##############################################################################
unit BoletosAPISicoob;

interface

uses System.SysUtils, System.Classes, System.JSON, IdHTTP, DataModFirenet;

type
  TSicoobAPI = class
  private
    FDM: TDMFirenet;
    FConta: Integer;
    FClientID: String;
    FNumeroCliente: Int64;     //codigo do cooperado (CON_CEDENTE + CON_CEDENTEDIGITO).
    FModalidade: Integer;      //CON_MODALIDADE (1 = simples com registro).
    FContaCorrente: Int64;     //CON_CONTA + CON_CONTADIGITO.
    FArquivoCRT, FArquivoKEY: String;
    FLog: TStrings;
    function CriarHTTP: TIdHTTP;
    function Token: String;
    function Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
    function AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
    function NossoNumeroAPI: Int64;
    function MontarBoleto: TJSONObject;
    function ConsultarDetalhe(out Detalhe: TJSONObject; out Mensagem: String): Boolean;
    procedure AtualizarPeloDetalhe(Codigo: Integer; Detalhe: TJSONObject);
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    destructor Destroy; override;
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray);
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray);
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray);
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
    function PDF(Codigo: Integer): String;
  end;

const
  BANCO_SICOOB=756;

implementation
uses System.IOUtils, System.Math, System.StrUtils, System.SyncObjs, System.Generics.Collections, IdSSLOpenSSL, BoletosComum;

const
  URLBase='https://api.sicoob.com.br/cobranca-bancaria/v3'; //sandbox: https://sandbox.sicoob.com.br/sicoob/sandbox/cobranca-bancaria/v3
  URLToken='https://auth.sicoob.com.br/auth/realms/cooperado/protocol/openid-connect/token';
  Escopos='boletos_inclusao boletos_consulta boletos_alteracao'; //os mesmos do ConfigurarBancoSicoob do Firenet.
  TamanhoLog=4000; //o PDF pode ser grande: o log guarda so o comeco.

type
  TTokenSicoob=record
    Token: String;
    Validade: TDateTime;
  end;

var
  //token guardado por client_id ate perto de vencer.
  Tokens: TDictionary<String,TTokenSicoob>;
  TokensLock: TCriticalSection;

function Texto(Obj: TJSONObject; const Caminho: String): String;
//valor pelo caminho (ex.: 'resultado.qrCode'); vazio se nao existir ou vier null.
var V: TJSONValue;
begin
  Result:='';
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if Assigned(V) and not (V is TJSONNull) and not (V is TJSONObject) and not (V is TJSONArray) then
  Result:=V.Value;
end;

function DataISO(const Valor: String): TDate;
//aaaa-mm-dd (pode vir com a hora depois). Invalida = 0.
var D: TDateTime;
begin
  if TryEncodeDate(StrToIntDef(Copy(Valor,1,4),0),StrToIntDef(Copy(Valor,6,2),0),StrToIntDef(Copy(Valor,9,2),0),D) then
  Result:=D else
  Result:=0;
end;

function ValorDoTexto(const Valor: String): Extended;
//valor depois do "R$" na descricao do historico (ex.: 'Liquidação - R$ 1.234,56'), como o ACBrBoletoRet_Sicoob_V3.
var
  P: Integer;
  S: String;
  C: Char;
begin
  Result:=0;
  P:=Pos('R$',Valor);
  if P=0 then Exit;
  S:='';
  for C in Copy(Valor,P+2,Length(Valor)) do
  begin
    if CharInSet(C,['0'..'9','.',',']) then S:=S+C else
    if (S<>'') and (C<>' ') then Break;
  end;
  if Pos(',',S)>0 then
  S:=StringReplace(StringReplace(S,'.','',[rfReplaceAll]),',','.',[]); //formato brasileiro.
  Result:=StrToFloatDef(S,0,TFormatSettings.Invariant);
end;

function SemAcento(const Valor: String): String;
const
  ComAcento='ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  SemAcentos='AAAAAEEEEIIIIOOOOOUUUUC';
var I, P: Integer;
begin
  Result:=UpperCase(Trim(Valor));
  for I:=1 to Length(Result) do
  begin
    P:=Pos(Result[I],ComAcento);
    if P>0 then Result[I]:=SemAcentos[P];
  end;
end;

function MensagemErro(Status: Integer; const Resposta: String): String;
//erro do Sicoob: {"mensagens":[{"mensagem":..., "codigo":...}]}; do token: {"error":..., "error_description":...}.
var
  JSON: TJSONValue;
  Mensagens: TJSONValue;
  Mensagem: TJSONValue;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then
    begin
      Mensagens:=TJSONObject(JSON).FindValue('mensagens');
      if Mensagens is TJSONArray then
      for Mensagem in TJSONArray(Mensagens) do
      if Mensagem is TJSONObject then
      Result:=Trim(Result+' '+Texto(TJSONObject(Mensagem),'mensagem')+IfThen(Texto(TJSONObject(Mensagem),'codigo')<>'',' ('+Texto(TJSONObject(Mensagem),'codigo')+')','')+'.');
      if Result='' then Result:=Trim(Texto(TJSONObject(JSON),'error')+' '+Texto(TJSONObject(JSON),'error_description'));
      if Result='' then Result:=Texto(TJSONObject(JSON),'message');
    end;
  finally
    JSON.Free;
  end;
  if Result='' then Result:=Copy(Resposta,1,300);
  Result:='ERRO '+Status.ToString+' DO SICOOB. '+Trim(Result);
end;

{ TSicoobAPI }

constructor TSicoobAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
//le os dados da conta e grava o certificado e a chave em arquivos temporarios (o OpenSSL do Indy le de arquivo).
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
  FDM.Query1.SQL.Add(
    'select CON_BANCO, CON_CLIENTID, CON_CEDENTE, CON_CEDENTEDIGITO, CON_CONTA, CON_CONTADIGITO, CON_MODALIDADE, '+
    'CON_CERTIFICADOCRT, CON_CERTIFICADOKEY from CONTAS where CON_CODIGO=:codigo');
  FDM.Query1.ParamByName('codigo').AsInteger:=Conta;
  FDM.Query1.Open;
  if FDM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');
  if FDM.Query1.FieldByName('CON_BANCO').AsInteger<>BANCO_SICOOB then
  raise Exception.Create('Esta conta não é do Sicoob.');

  FClientID:=Trim(FDM.Query1.FieldByName('CON_CLIENTID').AsString);
  FNumeroCliente:=StrToInt64Def(SoDigitos(FDM.Query1.FieldByName('CON_CEDENTE').AsString+FDM.Query1.FieldByName('CON_CEDENTEDIGITO').AsString),0);
  FContaCorrente:=StrToInt64Def(SoDigitos(FDM.Query1.FieldByName('CON_CONTA').AsString+FDM.Query1.FieldByName('CON_CONTADIGITO').AsString),0);
  FModalidade:=FDM.Query1.FieldByName('CON_MODALIDADE').AsInteger;
  if FModalidade=0 then FModalidade:=1;
  CRT:=FDM.Query1.FieldByName('CON_CERTIFICADOCRT').AsBytes;
  KEY:=FDM.Query1.FieldByName('CON_CERTIFICADOKEY').AsBytes;
  FDM.Query1.Close;

  if FClientID='' then
  raise Exception.Create('Informe o Client ID da integração com o Sicoob no cadastro da conta.');
  if FNumeroCliente=0 then
  raise Exception.Create('Informe o código do cedente (número do cooperado no Sicoob) no cadastro da conta.');
  if (Length(CRT)=0) or (Length(KEY)=0) then
  raise Exception.Create('Envie o certificado A1 da empresa em PEM (.pem/.crt e .key) pelo botão Certificado API do cadastro da conta.');

  Base:=TPath.Combine(TPath.GetTempPath,'phill_sicoob_'+TGUID.NewGuid.ToString.Replace('{','').Replace('}',''));
  FArquivoCRT:=Base+'.crt';
  FArquivoKEY:=Base+'.key';
  TFile.WriteAllBytes(FArquivoCRT,CRT);
  TFile.WriteAllBytes(FArquivoKEY,KEY);
end;

destructor TSicoobAPI.Destroy;
begin
  if (FArquivoCRT<>'') and FileExists(FArquivoCRT) then DeleteFile(FArquivoCRT);
  if (FArquivoKEY<>'') and FileExists(FArquivoKEY) then DeleteFile(FArquivoKEY);
  inherited;
end;

function TSicoobAPI.CriarHTTP: TIdHTTP;
//mTLS: o Sicoob exige o certificado em todas as chamadas, inclusive na do token.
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

function TSicoobAPI.Token: String;
//client_credentials so com o client_id (o Sicoob nao usa client_secret: a autenticacao e pelo certificado).
var
  Item: TTokenSicoob;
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
    Params.Add('scope='+Escopos);
    Params.Add('grant_type=client_credentials');
    HTTP.Request.ContentType:='application/x-www-form-urlencoded';
    try
      HTTP.Post(URLToken,Params,Resposta);
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar no Sicoob. Confira o certificado e a chave da conta. ('+ex.Message+')');
    end;
    FLog.Add('POST token -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode<>200 then
    raise Exception.Create('Não foi possível obter o token do Sicoob. Confira o Client ID e o certificado. '+MensagemErro(HTTP.ResponseCode,Resposta.DataString));

    Result:='';
    Expira:=300;
    JSON:=TJSONObject.ParseJSONValue(Resposta.DataString);
    try
      if JSON is TJSONObject then
      begin
        Result:=Texto(TJSONObject(JSON),'access_token');
        Expira:=StrToIntDef(Texto(TJSONObject(JSON),'expires_in'),300);
      end;
    finally
      JSON.Free;
    end;
    if Result='' then
    raise Exception.Create('O Sicoob não devolveu o token de acesso.');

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

function TSicoobAPI.Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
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
    HTTP.Request.CustomHeaders.Values['client_id']:=FClientID;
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

function TSicoobAPI.AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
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

function TSicoobAPI.NossoNumeroAPI: Int64;
//o BOL_NOSSONUMERO do Sicoob (PrepararBoleto) tem agencia (4) + cedente (10) + numero do boleto (7) + DV (1).
//A API usa so os 8 ultimos (numero + DV), como o MontarCampoNossoNumero do ACBr.
var NossoNumero: String;
begin
  NossoNumero:=SoDigitos(FDM.TBBoletosBOL_NOSSONUMERO.Value);
  if Length(NossoNumero)<8 then
  raise Exception.Create('Boleto sem o nosso número do Sicoob. Abra e grave o boleto no cadastro para gerar.');
  Result:=StrToInt64(Copy(NossoNumero,Length(NossoNumero)-7,8));
end;

function TSicoobAPI.MontarBoleto: TJSONObject;
//corpo do POST /boletos com o boleto aberto na TBBoletos (dados do titulo do PngBitBtnRegistrarClick do Firenet, montados
//como o RequisicaoJson do ACBrBoletoW_Sicoob_V3).
var
  Pagador: TJSONObject;
  Mensagens: TJSONArray;
  I, Dias: Integer;
  Taxa: Extended;
  Instrucao, Especie: String;
  DataJuros: TDate;

  procedure Campo(Obj: TJSONObject; const Nome, Valor: String; Tamanho: Integer);
  begin
    if Trim(Valor)<>'' then
    Obj.AddPair(Nome,Copy(Trim(Valor),1,Tamanho));
  end;

  function Valor2(V: Extended): TJSONNumber;
  begin
    Result:=TJSONNumber.Create(RoundTo(V,-2));
  end;

  function DataAPI(D: TDate): String;
  begin
    Result:=FormatDateTime('yyyy-mm-dd',D);
  end;

begin
  Result:=TJSONObject.Create;
  Result.AddPair('numeroCliente',TJSONNumber.Create(FNumeroCliente));
  Result.AddPair('codigoModalidade',TJSONNumber.Create(FModalidade));
  Result.AddPair('numeroContaCorrente',TJSONNumber.Create(FContaCorrente));

  //especie: 02 = DM (duplicata mercantil), 03 = DMI (duplicata mercantil por indicacao), como no Firenet.
  Especie:='DM';
  if Copy(FDM.TBBoletosBOL_ESPECIEDOC.Value,1,2)='03' then Especie:='DMI';
  Result.AddPair('codigoEspecieDocumento',Especie);

  if FDM.TBBoletosBOL_DTCADASTRO.IsNull then
  Result.AddPair('dataEmissao',DataAPI(Date)) else
  Result.AddPair('dataEmissao',DataAPI(FDM.TBBoletosBOL_DTCADASTRO.Value));
  Result.AddPair('nossoNumero',TJSONNumber.Create(NossoNumeroAPI));
  Result.AddPair('seuNumero',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('identificacaoBoletoEmpresa',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('identificacaoEmissaoBoleto',TJSONNumber.Create(2));      //2 = o cliente emite.
  Result.AddPair('identificacaoDistribuicaoBoleto',TJSONNumber.Create(2)); //2 = o cliente distribui.
  Result.AddPair('valor',Valor2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  Result.AddPair('dataVencimento',DataAPI(FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Result.AddPair('numeroParcela',TJSONNumber.Create(1));
  Result.AddPair('aceite',TJSONBool.Create(FDM.TBBoletosBOL_ACEITE.Value='A'));

  //protesto: 1 = dias corridos, 2 = dias uteis. A negativacao nao vai (no Firenet tambem nao chegava ao banco).
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  begin
    Dias:=Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value);
    if Dias>0 then
    begin
      Result.AddPair('codigoProtesto',TJSONNumber.Create(System.Math.IfThen(FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO',1,2)));
      Result.AddPair('numeroDiasProtesto',TJSONNumber.Create(Dias));
    end;
  end;

  //desconto nao vai para o banco (como no Firenet).
  Result.AddPair('tipoDesconto',TJSONNumber.Create(0));

  //juros de mora: 1 = valor por dia, 2 = taxa mensal, 3 = isento. Taxa diaria vira mensal (x30) e valor mensal vira diario (/30).
  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if FDM.TBBoletosBOL_DTJUROSAPOS.IsNull then
  DataJuros:=FDM.TBBoletosBOL_DTVENCIMENTO.Value+1 else
  DataJuros:=FDM.TBBoletosBOL_DTJUROSAPOS.Value;
  if (Taxa>0) and ((FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA')) then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Taxa:=Taxa*30;
    Result.AddPair('tipoJurosMora',TJSONNumber.Create(2));
    Result.AddPair('dataJurosMora',DataAPI(DataJuros));
    Result.AddPair('valorJurosMora',Valor2(Taxa));
  end else
  if (Taxa>0) and ((FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL')) then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Taxa:=Taxa/30;
    Result.AddPair('tipoJurosMora',TJSONNumber.Create(1));
    Result.AddPair('dataJurosMora',DataAPI(DataJuros));
    Result.AddPair('valorJurosMora',Valor2(Taxa));
  end else
  begin
    Result.AddPair('tipoJurosMora',TJSONNumber.Create(3));
    Result.AddPair('valorJurosMora',TJSONNumber.Create(0));
  end;

  //multa: 1 = valor fixo, 2 = percentual, 0 = isento. Vale a partir do dia seguinte ao vencimento (DataMulta do Firenet).
  if (FDM.TBBoletosBOL_MULTA.AsExtended>0) and ((FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') or (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO')) then
  begin
    Result.AddPair('tipoMulta',TJSONNumber.Create(System.Math.IfThen(FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO',1,2)));
    Result.AddPair('dataMulta',DataAPI(FDM.TBBoletosBOL_DTVENCIMENTO.Value+1));
    Result.AddPair('valorMulta',Valor2(FDM.TBBoletosBOL_MULTA.AsExtended));
  end else
  begin
    Result.AddPair('tipoMulta',TJSONNumber.Create(0));
    Result.AddPair('valorMulta',TJSONNumber.Create(0));
  end;

  Pagador:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then
  Pagador.AddPair('numeroCpfCnpj',SoDigitos(FDM.TBBoletosBOL_CNPJ.Value)) else
  Pagador.AddPair('numeroCpfCnpj',SoDigitos(FDM.TBBoletosBOL_CPF.Value));
  Campo(Pagador,'nome',FDM.TBBoletosBOL_NOME.Value,50);
  Campo(Pagador,'endereco',Trim(FDM.TBBoletosBOL_ENDERECO.Value+' '+FDM.TBBoletosBOL_NUMERO.Value),40);
  Campo(Pagador,'bairro',FDM.TBBoletosBOL_BAIRRO.Value,30);
  Campo(Pagador,'cidade',FDM.TBBoletosBOL_CIDADE.Value,40);
  Campo(Pagador,'cep',SoDigitos(FDM.TBBoletosBOL_CEP.Value),8);
  Campo(Pagador,'uf',FDM.TBBoletosBOL_ESTADO.Value,2);
  Result.AddPair('pagador',Pagador);

  //instrucoes 1 a 5 (ate 40 caracteres cada).
  Mensagens:=TJSONArray.Create;
  for I:=1 to 5 do
  begin
    Instrucao:=Trim(FDM.TBBoletos.FieldByName('BOL_INSTRUCAO'+I.ToString).AsString);
    if Instrucao<>'' then Mensagens.Add(Copy(Instrucao,1,40));
  end;
  if Mensagens.Count>0 then
  Result.AddPair('mensagensInstrucao',Mensagens) else
  Mensagens.Free;

  Result.AddPair('gerarPdf',TJSONBool.Create(False));
  Result.AddPair('codigoCadastrarPIX',TJSONNumber.Create(1)); //boleto com Pix (IndicadorPix do Firenet).
end;

function TSicoobAPI.ConsultarDetalhe(out Detalhe: TJSONObject; out Mensagem: String): Boolean;
//GET /boletos?numeroCliente&codigoModalidade&nossoNumero do boleto aberto na TBBoletos (tpConsultaDetalhe do ACBr).
//Devolve o JSON inteiro em Detalhe (o chamador libera); os dados ficam em "resultado".
var
  JSON: TJSONValue;
  Resposta: String;
  Status: Integer;
begin
  Result:=False;
  Detalhe:=nil;
  Mensagem:='';
  Resposta:=Requisitar('GET','/boletos?numeroCliente='+FNumeroCliente.ToString+'&codigoModalidade='+FModalidade.ToString+
                             '&nossoNumero='+NossoNumeroAPI.ToString,'',Status);
  if Status=204 then
  begin
    Mensagem:='BOLETO NÃO ENCONTRADO NO SICOOB.';
    Exit;
  end;
  if Status<>200 then
  begin
    Mensagem:=MensagemErro(Status,Resposta);
    Exit;
  end;
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  if not (JSON is TJSONObject) or not (TJSONObject(JSON).FindValue('resultado') is TJSONObject) then
  begin
    JSON.Free;
    Mensagem:='RETORNO INESPERADO DO SICOOB. VERIFIQUE O RETORNO DO BANCO.';
    Exit;
  end;
  Detalhe:=TJSONObject(JSON);
  Result:=True;
end;

procedure TSicoobAPI.AtualizarPeloDetalhe(Codigo: Integer; Detalhe: TJSONObject);
//grava no boleto em aberto o Pix copia e cola (que no Firenet marca o boleto como registrado) e, se o banco devolveu barras
//e linha digitavel diferentes das calculadas, as do banco.
var
  Pix, Barras, Linha: String;
begin
  Pix:=Texto(Detalhe,'resultado.qrCode');
  Barras:=SoDigitos(Texto(Detalhe,'resultado.codigoBarras'));
  Linha:=SoDigitos(Texto(Detalhe,'resultado.linhaDigitavel'));

  if Pix<>'' then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_QRCODEPIX=:pix where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('pix').AsString:=Pix;
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
  end;

  if (Length(Barras)=44) and (Length(Linha)=47) and (Barras<>SoDigitos(FDM.TBBoletosBOL_CODIGOBARRAS.Value)) then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOBARRAS=:barras, BOL_LINHADIGITAVEL=:linha where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('barras').AsString:=Barras;
    FDM.Query1.ParamByName('linha').AsString:=FormatarLinhaDigitavel(Linha);
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
    FLog.Add('Boleto '+Codigo.ToString+': código de barras e linha digitável atualizados com os do banco.');
    FLog.Add('');
  end;
end;

procedure TSicoobAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnRegistrarClick do Firenet para o Sicoob. O nosso numero vai junto, entao barras e linha digitavel calculadas no
//sistema continuam valendo; o banco devolve o Pix.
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
      AtualizarPeloDetalhe(Codigo,TJSONObject(JSON));
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    if FDM.TBBoletosBOL_QRCODEPIX.Value<>'' then
    Resultados.AddElement(ResultadoBoleto(FDM,'EM ABERTO','BOLETO REGISTRADO COM SUCESSO.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'EM ABERTO','BOLETO REGISTRADO, MAS O BANCO NÃO DEVOLVEU O PIX. USE O DETALHAR.',0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSicoobAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnDetalharClick do Firenet: consulta o boleto no banco e completa o Pix, se faltar.
var
  Detalhe: TJSONObject;
  Situacao, Mensagem: String;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if not ConsultarDetalhe(Detalhe,Mensagem) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      AtualizarPeloDetalhe(Codigo,Detalhe);
      Situacao:=SemAcento(Texto(Detalhe,'resultado.situacaoBoleto'));
    finally
      Detalhe.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and (Situacao='LIQUIDADO') then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSicoobAPI.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnCancelarClick do Firenet (tpBaixa/CancelamentoSicoob): pede a baixa do boleto no banco. Como no Firenet, o boleto
//do sistema continua como esta; o cancelamento dele e feito no cadastro de boletos.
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
      Corpo.AddPair('numeroCliente',TJSONNumber.Create(FNumeroCliente));
      Corpo.AddPair('codigoModalidade',TJSONNumber.Create(FModalidade));
      Resposta:=Requisitar('POST','/boletos/'+NossoNumeroAPI.ToString+'/baixar',Corpo.ToJSON,Status);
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

procedure TSicoobAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//PngBitBtnBaixarClick + LiquidacaoSicoob do Firenet: consulta o boleto marcado e, se estiver liquidado, baixa no sistema
//com a data e o valor do historico de liquidacao (tipoHistorico 6).
var
  Detalhe: TJSONObject;
  Historico: TJSONValue;
  Item: TJSONValue;
  Situacao, Mensagem: String;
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
    DataPagamento:=0;
    ValorPago:=0;
    try
      Situacao:=SemAcento(Texto(Detalhe,'resultado.situacaoBoleto'));
      Historico:=Detalhe.FindValue('resultado.listaHistorico');
      if Historico is TJSONArray then
      for Item in TJSONArray(Historico) do
      if (Item is TJSONObject) and (Texto(TJSONObject(Item),'tipoHistorico')='6') then //6 = liquidacao/baixa.
      begin
        DataPagamento:=DataISO(Texto(TJSONObject(Item),'dataHistorico'));
        ValorPago:=ValorDoTexto(Texto(TJSONObject(Item),'descricaoHistorico'));
      end;
    finally
      Detalhe.Free;
    end;

    if Situacao='BAIXADO' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO FOI BAIXADO NO BANCO'+IfThen(DataPagamento>0,' NO DIA '+DateToStr(DataPagamento),'')+'.',
        FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;
    if Situacao<>'LIQUIDADO' then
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
      //valor pago zero (nao veio no historico) = valor total do boleto (BaixarBoleto).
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

function TSicoobAPI.PDF(Codigo: Integer): String;
//segunda via do boleto gerada pelo banco, em base64 (GET /boletos/segunda-via ... &gerarPdf=true devolve resultado.pdfBoleto).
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
  if FDM.TBBoletosBOL_QRCODEPIX.Value='' then
  raise Exception.Create('Boleto ainda não registrado no banco.');

  Resposta:=Requisitar('GET','/boletos/segunda-via?numeroCliente='+FNumeroCliente.ToString+'&codigoModalidade='+FModalidade.ToString+
                             '&nossoNumero='+NossoNumeroAPI.ToString+'&gerarPdf=true','',Status);
  if Status<>200 then
  raise Exception.Create(MensagemErro(Status,Resposta));

  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then Result:=Texto(TJSONObject(JSON),'resultado.pdfBoleto');
  finally
    JSON.Free;
  end;
  if Result='' then
  raise Exception.Create('O banco não devolveu o PDF do boleto.');
end;

initialization
  Tokens:=TDictionary<String,TTokenSicoob>.Create;
  TokensLock:=TCriticalSection.Create;

finalization
  FreeAndNil(Tokens);
  FreeAndNil(TokensLock);

end.
