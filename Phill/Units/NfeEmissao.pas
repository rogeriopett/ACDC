//Atualizacoes:
//2026.12.03 - Criada: emissao da NFe na SEFAZ pelo Angus (rota firenet/nfes), pela NFe_Util da FlexDocs.
//             Enviar (EnviarNFeSincronoRTC e as funcoes Montar* do NfeFuncoes do Firenet), Consultar NFe (ConsultarNFe1Click),
//             Informar protocolo (FormNfeProtocolo) e Recriar XML procNFe (RecriarArquivoXMLprocNFe1Click).
//2026.12.04 - Notas referenciadas, adicoes da DI, EMP_IMINFORMAR e FOR_CNPJ (contabilidade) pelo DM (TBNfeRef, TBNfeItensAdicoes e
//             TBEmpresa, incluidos pelo usuario), no lugar das queries proprias.
//2026.12.09 - MontarItemDI: item com declaracao de importacao e sem adicao para com mensagem (a SEFAZ exige ao menos uma).
unit NfeEmissao;

//##############################################################################
// Port do NfeFuncoes do Firenet (leiaute da reforma tributaria, RTC). O DM   //
// global do Firenet virou o campo DM da TMontagemNFe, entao as funcoes       //
// Montar* ficaram quase iguais. Trocas:                                      //
// - certificado: o da base (NomeCertificadoFlexDocs), no lugar do            //
//   PAR_NOMECERTIFICADO;                                                     //
// - XMLs na pasta da empresa no Phill (PastaNfe), no lugar do                //
//   PAR_REPOSITORIONFE;                                                      //
// - QYAux4 (lotes): query propria;                                           //
// - TBNfeItensAdicoes sem MasterSource: o parametro NFI_CODIGO e passado     //
//   item a item;                                                             //
// - parcelas da cobranca: lidas do NFE_CONDICAOMEMO (no Firenet, do DBMemo2  //
//   da tela, que mostra o mesmo campo);                                      //
// - mensagens da tela (Memo1): voltam no JSON.                               //
// O envio no leiaute antigo (EnviarNFeSincrono do FormNfe, quando            //
// PAR_REFORMATRIBUTARIA=N) nao foi portado.                                  //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Consultar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InformarProtocolo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function RecriarProcNFe(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

implementation
uses System.Classes, System.IOUtils, System.RegularExpressions, Data.DB, FireDAC.Comp.Client, DataSet.Serialize, Main, Funcoes,
     NFe_Util_2G_TLB, NfeComum;

const
  PrefixLog='NFE.EMISSAO: ';

type
  TMontagemNFe = class
  private
    DM: TDMFirenet;
    function Query: TFDQuery;
    function MontarReferenciadas(const U: NFe_Util_2G_Interface): WideString;
    function MontarIdentificacao(const U: NFe_Util_2G_Interface): WideString;
    function MontarEmitente(const U: NFe_Util_2G_Interface): WideString;
    function MontarDestinatario(const U: NFe_Util_2G_Interface): WideString;
    function MontarProdutos(const U: NFe_Util_2G_Interface): WideString;
    function MontarTotais(const U: NFe_Util_2G_Interface): WideString;
    function MontarTransportadora(const U: NFe_Util_2G_Interface): WideString;
    function MontarCobranca(const U: NFe_Util_2G_Interface): WideString;
    function MontarPagamento(const U: NFe_Util_2G_Interface): WideString;
    function MontarInfoAdicional(const U: NFe_Util_2G_Interface): WideString;
    function MontarExportacao(const U: NFe_Util_2G_Interface): WideString;
    function MontarAutXML(const U: NFe_Util_2G_Interface): WideString;
    function MontarRespTecnico(const U: NFe_Util_2G_Interface): WideString;
    function MontarIntermediador(const U: NFe_Util_2G_Interface): WideString;
    function MontarItem(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemRastro(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemDetExportacao(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemDI(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemPIS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemPISST(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemCOFINS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemCOFINSST(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemIPI(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemII(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemISS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemICMS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemICMSUFDest(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemIS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemIBSCBS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemImposto(const U: NFe_Util_2G_Interface; ICMS, IPI, II, PIS, PISST, COFINS, COFINSST, ISS, ICMSUFDest, IS_, IBSCBS: WideString): WideString;
  public
    constructor Create(ADM: TDMFirenet);
    function MontarXMLNFe: WideString;
  end;

//###### AUXILIARES (as do Funcoes1 do Firenet) #######

function LimparFormatacao(Campo: String): String;
begin
  Result:=Campo.Replace('.','').Replace(',','').Replace('-','').Replace('/','').Replace(' ','').Replace('(','').Replace(')','');
end;

function Zeros(const Texto: String; Tamanho: Integer): String;
//AlignText(Texto,'0',Tamanho,taRight) do Firenet.
begin
  Result:=Texto;
  while Length(Result)<Tamanho do Result:='0'+Result;
end;

function DateToFBDate(Data: TDate): String;
begin
  Result:=FormatDateTime('yyyy"-"mm"-"dd',Data);
end;

function UTC(Data: TDate; Hora: TTime; const Fuso: String): String;
begin
  Result:=FormatDateTime('yyyy"-"mm"-"dd',Data)+'T'+FormatDateTime('hh":"nn":"ss',Hora)+Fuso;
end;

function DeleteLineBreaks(const S: String): String;
begin
  Result:=S.Replace(#13,' ').Replace(#10,' ');
end;

function RemoveAcentosXML(Str: String): String;
const ComAcento='`´''^~àáâãäèéêëìíîïòóôõöùúûüçñÀÁÂÃÄÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÇÑºª§¦€Æµ·¥';
      SemAcento='     aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN    ECAAANA';
var X: Integer;
begin
  for X:=1 to Length(Str) do
  begin
    if Pos(Str[X],ComAcento)<>0 then
    Str[X]:=SemAcento[Pos(Str[X],ComAcento)];
  end;
  Result:=Str;
end;

function ValorComPonto(Valor: Extended; Decs: Integer): String;
//Decimais2 do Firenet com a virgula trocada por ponto (sem depender da configuracao regional).
var FSPonto: TFormatSettings;
begin
  FSPonto:=TFormatSettings.Create;
  FSPonto.DecimalSeparator:='.';
  FSPonto.ThousandSeparator:=#0;
  Result:=FormatFloat('0.'+StringOfChar('0',Decs),Decimais(Valor,Decs),FSPonto);
end;

function LerValorMoeda(Texto: String): Extended;
//valor do Format('%m') das parcelas do NFE_CONDICAOMEMO (R$ 1.234,56) em numero.
var FSPonto: TFormatSettings;
begin
  Texto:=Trim(Texto.Replace('R$','').Replace(' ',''));
  if Pos(',',Texto)>0 then Texto:=Texto.Replace('.','').Replace(',','.');
  FSPonto:=TFormatSettings.Create;
  FSPonto.DecimalSeparator:='.';
  Result:=StrToFloat(Texto,FSPonto);
end;

function LerData(const Texto: String): TDate;
//dd/mm/aaaa.
begin
  Result:=EncodeDate(StrToInt(Copy(Texto,7,4)),StrToInt(Copy(Texto,4,2)),StrToInt(Copy(Texto,1,2)));
end;

function TraduzirErroSchemaSEFAZ(const AErroBruto: String): String;
var
  vMatches: TMatchCollection;
  vMatch: TMatch;
  vListaErros: TStringList;
  vCampo, vConteudo, vErroTraduzido: String;
begin
  Result:='';
  vListaErros:=TStringList.Create;
  try
    // Expressão regular para capturar o Campo, Conteúdo e a mensagem de Erro interna
    // Ela procura por padrões como: Campo:[NCM] Conteúdo:[0] Erro:...
    vMatches:=TRegEx.Matches(AErroBruto, 'Campo:\[(.*?)\]\s+Conteúdo:\[(.*?)\]\s+Erro:(.*?)(?=(?:\s+\d+\s+-|\s*\]|$))');

    for vMatch in vMatches do
    begin
      vCampo    := vMatch.Groups[1].Value;
      vConteudo := vMatch.Groups[2].Value;
      vErroTraduzido := vMatch.Groups[3].Value;

      // ---- TRADUÇÃO DOS TERMOS TÉCNICOS DA SEFAZ ----
      if Pos('Falha na restrição Pattern',    vErroTraduzido) > 0 then vErroTraduzido:='O formato digitado está incorreto ou fora do padrão permitido.' else
      if Pos('O valor ''0'' é inválido',      vErroTraduzido) > 0 then vErroTraduzido:='Este campo não pode ser enviado com o valor zero.' else
      if Pos('apresenta conteúdo incompleto', vErroTraduzido) > 0 then vErroTraduzido:='Faltam informações obrigatórias para completar este grupo.' else
      if Pos('is not a valid value',          vErroTraduzido) > 0 then vErroTraduzido:='O valor informado não é aceito pelo sistema da Receita.';

      vErroTraduzido:=Trim(vErroTraduzido);
      vListaErros.Add(Format('• Campo [%s]: %s (Informado: "%s")', [vCampo, vErroTraduzido, vConteudo]));
    end;

    // Tratamento caso a RegEx não pegue o formato específico, mas ainda seja erro de Schema
    if vListaErros.Count = 0 then
    begin
      if Pos('infNFeSupl', AErroBruto) > 0 then
      vListaErros.Add('• Falha na estrutura do QR-Code ou assinatura da Nota Fiscal.') else
      vListaErros.Add('• O XML gerado possui campos obrigatórios ausentes ou com caracteres inválidos.');
    end;

    Result:='Atenção! A Nota Fiscal foi rejeitada pela Receita pelos seguintes motivos:'#13#10 + vListaErros.Text;
  finally
    vListaErros.Free;
  end;
end;

procedure SalvarArquivo(const FileName, Conteudo: String);
//UTF-8 sem BOM.
begin
  TFile.WriteAllBytes(FileName,TEncoding.UTF8.GetBytes(Conteudo));
end;

function RetornoOK(Msg: TJSONValue): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Msg);
end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function ApelidoUsuario(Req: THorseRequest): String;
//o GetUserFromToken cria um objeto novo a cada chamada.
var Usuario: TJSONObject;
begin
  Result:='';
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then Result:=Usuario.GetValue<String>('USU_APELIDO','');
  finally
    Usuario.Free;
  end;
end;

procedure AbrirNfe(DM: TDMFirenet; NFE_CODIGO: Integer);
//a nota, os itens, a empresa e os parametros (o Firenet deixa todos abertos).
begin
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then
  raise Exception.Create('Nenhuma NFe selecionada.');
  DM.TBNfeItens.Close;
  DM.TBNfeItens.ParamByName('NFE_CODIGO').AsInteger:=NFE_CODIGO;
  DM.TBNfeItens.Open;
  DM.AbrirEmpresaParametros;
end;

function TagXML(const XML, Tag: String): String;
//conteudo da primeira <Tag> do XML.
var M: TMatch;
begin
  M:=TRegEx.Match(XML,'<'+Tag+'>(.*?)</'+Tag+'>');
  if M.Success then Result:=M.Groups[1].Value else Result:='';
end;

{ TMontagemNFe }

constructor TMontagemNFe.Create(ADM: TDMFirenet);
begin
  DM:=ADM;
end;

function TMontagemNFe.Query: TFDQuery;
//query propria na conexao da requisicao (quem chama libera).
begin
  Result:=TFDQuery.Create(nil);
  Result.Connection:=DM.FDConnection1;
end;

function TMontagemNFe.MontarXMLNFe: WideString;
var
  U: NFe_Util_2G_Interface;
  Identificacao, Emitente, Destinatario, Detalhes,
  Transportadora, TotalNota, Cobranca, Pagamento,
  InfoAdicional, Exporta, Compra, AutXML, InfoRespTecnico,
  InfIntermed, Agropecuario: WideString;
begin
  U := CoUtil.Create;
  try
    Identificacao  := MontarIdentificacao(U);
    Emitente       := MontarEmitente(U);
    Destinatario   := MontarDestinatario(U);
    Detalhes       := MontarProdutos(U);
    Transportadora := MontarTransportadora(U);
    TotalNota      := MontarTotais(U);
    Cobranca       := MontarCobranca(U);
    Pagamento      := MontarPagamento(U);
    InfoAdicional  := MontarInfoAdicional(U);
    Exporta        := MontarExportacao(U);
    Compra         := ''; //MontarCompra do Firenet: vazio.
    AutXML         := MontarAutXML(U);
    InfoRespTecnico:= MontarRespTecnico(U);
    InfIntermed    := MontarIntermediador(U);
    Agropecuario   := ''; //MontarAgropecuario do Firenet: vazio.

    Result:=U.NFe2024003(
      DM.TBParametrosPAR_VERSAOXML.Value,
      DM.TBNfeNFE_CHAVEACESSO.Value,
      Identificacao, Emitente, '', Destinatario, '', '',
      Detalhes, TotalNota, Transportadora, Cobranca, Pagamento,
      InfoAdicional, Exporta, Compra, '', AutXML, InfoRespTecnico,
      InfIntermed, Agropecuario
    );
  finally
    U:=nil;
  end;
end;

function TMontagemNFe.MontarReferenciadas(const U: NFe_Util_2G_Interface): WideString;
var NFRef: WideString;
begin
  NFRef:='';
  DM.TBNfeRef.Open; //MasterSource = DSNfe.
  DM.TBNfeRef.First;
  while not DM.TBNfeRef.Eof do
  begin
    if DM.TBNfeRefNFR_TIPO.Value='CF'  then NFRef:=NFRef+U.ECFRef(DM.TBNfeRefNFR_MODELO.Value, DM.TBNfeRefNFR_NUMERO.Value, DM.TBNfeRefNFR_COO.Value);
    if DM.TBNfeRefNFR_TIPO.Value='CTE' then NFRef:=NFRef+U.CTeRef(DM.TBNfeRefNFR_CHAVEACESSO.Value);
    if DM.TBNfeRefNFR_TIPO.Value='NFE' then NFRef:=NFRef+U.NFeRef(DM.TBNfeRefNFR_CHAVEACESSO.Value);
    if DM.TBNfeRefNFR_TIPO.Value='NFP' then NFRef:=NFRef+U.NFRefP(DM.TBNfeRefNFR_ESTADOCODIGO.Value,
                                                                  DM.TBNfeRefNFR_ANOMES.Value,
                                                                  LimparFormatacao(DM.TBNfeRefNFR_CNPJEMITENTE.Value),
                                                                  LimparFormatacao(DM.TBNfeRefNFR_CPFEMITENTE.Value),
                                                                  LimparFormatacao(DM.TBNfeRefNFR_IEEMITENTE.Value),
                                                                  StrToInt(DM.TBNfeRefNFR_MODELO.Value),
                                                                  DM.TBNfeRefNFR_SERIE.Value,
                                                                  DM.TBNfeRefNFR_NUMERO.Value);
    if DM.TBNfeRefNFR_TIPO.Value='NF'  then NFRef:=NFRef+U.NFRef(DM.TBNfeRefNFR_ESTADOCODIGO.Value,
                                                                 DM.TBNfeRefNFR_ANOMES.Value,
                                                                 LimparFormatacao(DM.TBNfeRefNFR_CNPJEMITENTE.Value),
                                                                 StrToInt(DM.TBNfeRefNFR_MODELO.Value),
                                                                 DM.TBNfeRefNFR_SERIE.Value,
                                                                 DM.TBNfeRefNFR_NUMERO.Value);
    DM.TBNfeRef.Next;
  end;
  Result:=NFRef;
end;
function TMontagemNFe.MontarIdentificacao(const U: NFe_Util_2G_Interface): WideString;
var idDest, tpNF: Integer;
  cMunFG, dhCont, xJust, tpNFCredito, tpNFDebito: String;
  NFRef, gCompraGov, gPagAntecipado: WideString;
begin
  NFRef:=MontarReferenciadas(U);

  tpNF:=0; //0:entrada 1:saida.
  if DM.TBNfeNFE_ENTRADASAIDA.Value='S' then
  tpNF:=1;
  dhCont:='';
  xJust:='';
  if DM.TBNfeNFE_TIPOEMISSAO.Value<>'1 - NORMAL' then
  begin
    dhCont:=UTC(DM.TBParametrosPAR_NFECONTINGENCIADATA.Value,DM.TBParametrosPAR_NFECONTINGENCIAHORA.Value,DM.TBParametrosPAR_FUSOHORARIO.Value);
    xJust:=DM.TBParametrosPAR_NFECONTINGENCIAJUST.Value;
  end;

  idDest:=1; //1=operação interna... se estado do cliente é diferente do estado da empresa, op interestadual (2).
  if DM.TBEmpresaEMP_ESTADO.Value<>DM.TBNfeNFE_ESTADO.Value then
  idDest:=2;
  if DM.TBNfeNFE_ESTADO.Value='EX' then //se estado=EX=Exterior.
  idDest:=3;

  tpNFCredito:='';
  if DM.TBNfeNFE_NOTACREDITO.Value<>'00 - NENHUM' then
  tpNFCredito:=Copy(DM.TBNfeNFE_NOTACREDITO.Value,1,2);

  tpNFDebito:='';
  if DM.TBNfeNFE_NOTADEBITO.Value<>'00 - NENHUM' then
  tpNFDebito:=Copy(DM.TBNfeNFE_NOTADEBITO.Value,1,2);

  cMunFG:='';
  if DM.TBNfeNFE_TIPOATENDIMENTO.Value='5 - OPERACAO PRESENCIAL FORA DO ESTABELECIMENTO' then
  cMunFG:=DM.TBNfeNFE_CIDADECODIGO.Value.ToString;

  gCompraGov:='';
  if DM.TBNfeNFE_GOVERNAMENTAL.Value<>'0 - NENHUM' then
  gCompraGov:=U.gCompraGov(
    StrToInt(Copy(DM.TBNfeNFE_GOVERNAMENTAL.Value,1,1)),
    DM.TBNfeNFE_GOVERNAMENTALALIQRED.AsExtended,
    StrToInt(Copy(DM.TBNfeNFE_GOVERNAMENTALOP.Value,1,1))
  );

  gPagAntecipado:='';

  Result:=U.identificadorRTC(
    DM.TBEmpresaEMP_ESTADOCODIGO.Value,
    StrToInt(DM.TBNfeNFE_CODIGONUMERICO.Value),
    DM.TBNfeNFE_CFOPDESC.Value,
    DM.TBNfeNFE_MODELO.Value,
    DM.TBNfeNFE_SERIE.Value,
    DM.TBNfeNFE_CODIGO.Value,
    UTC(DM.TBNfeNFE_DTEMISSAO.Value,Time,DM.TBParametrosPAR_FUSOHORARIO.Value),
    UTC(DM.TBNfeNFE_DTEMISSAO.Value,Time,DM.TBParametrosPAR_FUSOHORARIO.Value),
    tpNF,
    idDest, //1:op interna 2:op interestadual 3:op com exterior.
    IntToStr(DM.TBEmpresaEMP_CIDADECODIGO.Value),
    NFRef,
    1, //1:retrato 2:paisagem.
    StrToInt(Copy(DM.TBNfeNFE_TIPOEMISSAO.Value,1,1)),
    StrToInt(Copy(DM.TBNfeNFE_CHAVEACESSO.Value,Length(DM.TBNfeNFE_CHAVEACESSO.Value),1)),
    StrToInt(DM.TBParametrosPAR_TIPOAMBIENTE.Value),
    StrToInt(Copy(DM.TBNfeNFE_FINALIDADE.Value,1,1)),
    StrToInt(Copy(DM.TBNfeNFE_TIPOCONSUMIDOR.Value,1,1)), //0:nao consumidor final 1:consumidor final.
    StrToInt(Copy(DM.TBNfeNFE_TIPOATENDIMENTO.Value,1,1)),
    0, //0-app proprio, 1-avulsa pelo fisco, 2-avulsa pelo cont. pelo site, 3-app do fisco.
    'Runtime',
    dhCont,
    xJust,
    StrToInt(Copy(DM.TBNfeNFE_INTERMEDIADOR.Value,1,1)),
    cMunFG,
    tpNFDebito,
    tpNFCredito,
    gCompraGov,
    gPagAntecipado
  );
end;

function TMontagemNFe.MontarEmitente(const U: NFe_Util_2G_Interface): WideString;
var IM: String;
begin
  //IE ST da empresa no estado do cliente (no Firenet: DM.TBAliquotas.Locate).
  DM.TBAliquotas.Close;
  DM.TBAliquotas.ParamByName('codigo').AsString:=DM.TBNfeNFE_ESTADO.Value;
  DM.TBAliquotas.Open;
  IM:='';
  if (DM.TBEmpresaEMP_IMINFORMAR.Value='EM AMBAS') or (DM.TBEmpresaEMP_IMINFORMAR.Value='NA NFE') then
  IM:=LimparFormatacao(DM.TBEmpresaEMP_IM.Value);
  Result:=U.Emitente2G(
    LimparFormatacao(DM.TBEmpresaEMP_CNPJ.Value),
    '',
    DM.TBEmpresaEMP_NOME.Value,
    DM.TBEmpresaEMP_NOMEFANTASIA.Value,
    DM.TBEmpresaEMP_ENDERECO.Value,
    DM.TBEmpresaEMP_NUMERO.Value,
    '',
    DM.TBEmpresaEMP_BAIRRO.Value,
    IntToStr(DM.TBEmpresaEMP_CIDADECODIGO.Value),
    DM.TBEmpresaEMP_CIDADE.Value,
    DM.TBEmpresaEMP_ESTADO.Value,
    LimparFormatacao(DM.TBEmpresaEMP_CEP.Value),
    IntToStr(DM.TBEmpresaEMP_PAISCODIGO.Value),
    DM.TBEmpresaEMP_PAIS.Value,
    LimparFormatacao(DM.TBEmpresaEMP_FONE1.Value),
    LimparFormatacao(DM.TBEmpresaEMP_IE.Value),
    LimparFormatacao(DM.TBAliquotasALI_IEST.Value),
    IM,
    LimparFormatacao(DM.TBEmpresaEMP_CNAE.Value),
    Copy(DM.TBEmpresaEMP_ENQUADRAMENTO.Value,1,1)
  );
end;

function TMontagemNFe.MontarDestinatario(const U: NFe_Util_2G_Interface): WideString;
var CNPJ, CPF, Fone, IDEstrangeiro, IndIEDest, NumeroCob, xNome: String;
begin
  DM.TBClientes.Close;
  DM.TBClientes.ParamByName('codigo').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
  DM.TBClientes.Open;
  if DM.TBClientesCLI_IDESTRANGEIRO.Value<>'' then
  begin
    IDEstrangeiro:=DM.TBClientesCLI_IDESTRANGEIRO.Value;
    CNPJ:='';
    CPF:='';
  end else
  begin
    if DM.TBClientesCLI_TIPOPESSOA.Value='J' then
    begin
      IDEstrangeiro:='';
      CNPJ:=LimparFormatacao(DM.TBNfeNFE_CNPJ.Value);
      CPF:='';
    end else
    begin
      IDEstrangeiro:='';
      CNPJ:='';
      CPF:=LimparFormatacao(DM.TBNfeNFE_CPF.Value);
    end;
  end;

  //1 - CONTRIBUINTE ICMS
  //2 - CONTRIBUINTE ISENTO DE INSCRICAO
  //9 - NAO CONTRIBUINTE
  IndIEDest:=Copy(DM.TBClientesCLI_CONTRIBUINTEICMS.Value,1,1);

  if DM.TBParametrosPAR_TIPOAMBIENTE.Value='2' then
  xNome:='NF-E EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL' else
  xNome:=DM.TBNfeNFE_NOME.Value;
  NumeroCob:=DM.TBNfeNFE_NUMERO.Value;
  if NumeroCob='' then NumeroCob:='SN';
  Fone:=LimparFormatacao(DM.TBNfeNFE_FONE1.Value);
  if Fone.Length<11 then
  Fone:='';
  Result:=U.destinatario310(
    CNPJ, CPF, IDEstrangeiro, xNome, DM.TBNfeNFE_ENDERECO.Value, NumeroCob, DM.TBNfeNFE_COMPLEMENTO.Value,
    DM.TBNfeNFE_BAIRRO.Value, IntToStr(DM.TBNfeNFE_CIDADECODIGO.Value), DM.TBNfeNFE_CIDADE.Value,
    DM.TBNfeNFE_ESTADO.Value, LimparFormatacao(DM.TBNfeNFE_CEP.Value),
    IntToStr(DM.TBNfeNFE_PAISCODIGO.Value), DM.TBNfeNFE_PAIS.Value, Fone,
    IndIEDest, LimparFormatacao(DM.TBNfeNFE_IE.Value), LimparFormatacao(DM.TBClientesCLI_SUFRAMA.Value), '', ''
  );
end;

function TMontagemNFe.MontarProdutos(const U: NFe_Util_2G_Interface): WideString;
var Item: Integer;
  COFINS, COFINSST, Detalhes, IBSCBS, ICMS, ICMSUFDest, II, Imposto, IPI, ISS, IS_, ItemDetalhe, PIS, PISST, DFeReferenciado, Produto: WideString;
  InfAdProd: String;
begin
  Detalhes:='';
  DM.TBNfeItens.First;
  Item:=0;
  while not DM.TBNfeItens.Eof do
  begin
    Item      :=Item+1;

    PIS       :=MontarItemPIS(U);
    PISST     :=MontarItemPISST(U);
    COFINS    :=MontarItemCOFINS(U);
    COFINSST  :=MontarItemCOFINSST(U);
    IPI       :=MontarItemIPI(U);
    II        :=MontarItemII(U);
    ISS       :=MontarItemISS(U);
    ICMS      :=MontarItemICMS(U);
    ICMSUFDest:=MontarItemICMSUFDest(U);
    IS_       :=MontarItemIS(U); //rtc
    IBSCBS    :=MontarItemIBSCBS(U); //rtc

    if (DM.TBNfeNFE_FINALIDADE.Value='5 - NOTA DE CREDITO') or (DM.TBNfeNFE_FINALIDADE.Value='6 - NOTA DE DEBITO') then
    begin
      ICMS:='';
      IPI:='';
      II:='';
      PIS:='';
      PISST:='';
      COFINS:='';
      COFINSST:='';
      ICMSUFDest:='';
      ISS:='';
    end;

    Imposto:=MontarItemImposto(U, ICMS, IPI, II, PIS, PISST, COFINS, COFINSST, ISS, ICMSUFDest, IS_, IBSCBS);

    Produto:=MontarItem(U);

    InfAdProd:='';
    if DM.TBNfeItensNFI_QUANTIDADETROCA.AsExtended>0 then
    InfAdProd:='Abatimento Ref. Troca: '+DM.TBNfeItensNFI_DESCVALOR.AsString+' Qtde: '+DM.TBNfeItensNFI_QUANTIDADETROCA.AsString;

    DFeReferenciado:='';
    if DM.TBNfeItensNFI_DFEREF.Value<>'' then
    DFeReferenciado:=U.DFeReferenciado(DM.TBNfeItensNFI_DFEREF.Value,DM.TBNfeItensNFI_DFEREFITEM.Value);

    ItemDetalhe:=U.detalheRTC(
      Item,
      Produto,
      Imposto,
      InfAdProd,
      0,
      0,
      '', //obsContItem
      '', //obsFiscoItem
      DM.TBNfeItensNFI_VALORTOTAL.AsExtended,
      DFeReferenciado
    );

    Detalhes:=Detalhes+ItemDetalhe;

    DM.TBNfeItens.Next;
  end;
  Result:=Detalhes;
end;

function TMontagemNFe.MontarTotais(const U: NFe_Util_2G_Interface): WideString;
var vBC, vCOFINS, vICMS, vPIS: Currency;
  ICMSTot, ISSQNTot, retTrib, IBSCBSTot, gIBS, gCBS, gMono: WideString;
begin
  if DM.TBEmpresaEMP_ENQUADRAMENTO.Value='1 - SIMPLES NACIONAL' then
  begin
    if DM.TBNfeNFE_DESTACARIMPOSTOS.Value='S' then
    begin
      vBC:=DM.TBNfeNFE_BASEICMS.AsExtended;
      vICMS:=DM.TBNfeNFE_TOTALICMS.AsExtended;
      vPIS:=DM.TBNfeNFE_TOTALPIS.AsExtended;
      vCOFINS:=DM.TBNfeNFE_TOTALCOFINS.AsExtended;
    end else
    begin
      vBC:=0; //não destacar esses impostos para simples nacional... nas devolucoes deve destacar o IPI.
      vICMS:=0;
      vPIS:=0; //nao preencher pis e cofins para simples nacional.
      vCOFINS:=0;
    end;
  end else
  begin //demais empresas.
    vBC:=DM.TBNfeNFE_BASEICMS.AsExtended;
    vICMS:=DM.TBNfeNFE_TOTALICMS.AsExtended;
    vPIS:=DM.TBNfeNFE_TOTALPIS.AsExtended;
    vCOFINS:=DM.TBNfeNFE_TOTALCOFINS.AsExtended;
  end;

  ICMSTot:=U.totalICMSNT2023001(
    vBC, vICMS, DM.TBNfeNFE_BASEICMSST.AsExtended, DM.TBNfeNFE_TOTALICMSST.AsExtended,
    DM.TBNfeNFE_TOTALPRODUTOS.AsExtended+DM.TBNfeNFE_DESCVALOR.AsExtended,
    DM.TBNfeNFE_VALORFRETE.AsExtended, DM.TBNfeNFE_VALORSEGURO.AsExtended,
    DM.TBNfeNFE_DESCVALOR.AsExtended, DM.TBNfeNFE_TOTALII.AsExtended,
    DM.TBNfeNFE_TOTALIPI.AsExtended, vPIS, vCOFINS,
    DM.TBNfeNFE_VALORDESPACES.AsExtended, DM.TBNfeNFE_VALORTOTAL.AsExtended,
    DM.TBNfeNFE_TOTALTRIBUTOS.AsExtended, 0, DM.TBNfeNFE_TOTALICMSUFDEST.AsExtended,
    DM.TBNfeNFE_TOTALICMSUFREMET.AsExtended, 0, DM.TBNfeNFE_TOTALFCP.AsExtended,
    DM.TBNfeNFE_TOTALFCPST.AsExtended, 0, 0, 0, 0, 0, 0, 0, 0
  );

  ISSQNTot:=U.totalISS310(
    DM.TBNfeNFE_TOTALSERVICOS.AsExtended, DM.TBNfeNFE_BASEISS.AsExtended,
    DM.TBNfeNFE_TOTALISS.AsExtended,
    0, //total pis sobre servico.
    0, //total cofins sobre servico.
    DateToFBDate(DM.TBNfeNFE_DTPRESTSERVICO.Value), DM.TBNfeNFE_TOTALISSDEDUCAO.AsExtended,
    DM.TBNfeNFE_TOTALISSOUTROS.AsExtended, DM.TBNfeNFE_TOTALISSDESCINCOND.AsExtended,
    DM.TBNfeNFE_TOTALISSDESCCOND.AsExtended, DM.TBNfeNFE_TOTALISSRETENCAO.AsExtended,
    Copy(DM.TBEmpresaEMP_ENQUADRAMENTOISS.Value,1,1)
  );

  retTrib:=U.tributoRetido(0,0,0,DM.TBNfeNFE_BASEIRRF.AsExtended,DM.TBNfeNFE_TOTALIRRF.AsExtended,0,0);

  gIBS:=U.gIBSTot(
    DM.TBNfeNFE_IBSUFDIFERIMENTO.AsExtended,
    DM.TBNfeNFE_IBSUFDEVOLUCAO.AsExtended,
    DM.TBNfeNFE_IBSUFVALOR.AsExtended,
    DM.TBNfeNFE_IBSMUNDIFERIMENTO.AsExtended,
    DM.TBNfeNFE_IBSMUNDEVOLUCAO.AsExtended,
    DM.TBNfeNFE_IBSMUNVALOR.AsExtended,
    DM.TBNfeNFE_IBSVALOR.AsExtended,
    DM.TBNfeNFE_IBSCREDPRES.AsExtended,
    DM.TBNfeNFE_IBSCREDPRESSUS.AsExtended
  );

  gCBS:=U.gCBSTot(
    DM.TBNfeNFE_CBSDIFERIMENTO.AsExtended,
    DM.TBNfeNFE_CBSDEVOLUCAO.AsExtended,
    DM.TBNfeNFE_CBSVALOR.AsExtended,
    DM.TBNfeNFE_CBSCREDPRES.AsExtended,
    DM.TBNfeNFE_CBSCREDPRESSUS.AsExtended
  );

  gMono:=U.gMonoTot(
    DM.TBNfeNFE_IBSMONO.AsExtended,
    DM.TBNfeNFE_CBSMONO.AsExtended,
    DM.TBNfeNFE_IBSMONORETENCAO.AsExtended,
    DM.TBNfeNFE_CBSMONORETENCAO.AsExtended,
    DM.TBNfeNFE_IBSMONORETIDO.AsExtended,
    DM.TBNfeNFE_CBSMONORETIDO.AsExtended
  );

  //como no Firenet, vale a classificacao tributaria do ultimo item (TBClassTrib aberta pelo MontarItemIBSCBS).
  if DM.TBClassTribCLT_TIPOALIQUOTA.Value<>'3 - SEM ALIQUOTA' then
  IBSCBSTot:=U.IBSCBSTot(DM.TBNfeNFE_BASEIBSCBS.AsExtended, gIBS, gCBS, gMono) else
  IBSCBSTot:=U.IBSCBSTot(DM.TBNfeNFE_BASEIBSCBS.AsExtended, '', '', '');

  //o Firenet usa (NFE_VALORTOTAL - NFE_TOTALIPI) ate 2025 e o NFE_VALORTOTALRTC a partir de 2026.
  Result:=U.totalRTC(
    ICMSTot,
    ISSQNTot,
    retTrib,
    DM.TBNfeNFE_TOTALIS.AsExtended,
    IBSCBSTot,
    DM.TBNfeNFE_VALORTOTALRTC.AsExtended
  );
end;

function TMontagemNFe.MontarTransportadora(const U: NFe_Util_2G_Interface): WideString;
var CPF, CNPJ: String;
  EmpTransp, Lacres, Reboque, Veiculo, Volumes: WideString;
begin
  EmpTransp:='';
  Veiculo:='';
  Reboque:='';
  Volumes:='';
  if (not DM.TBNfeNFE_TRANSPCNPJ.IsNull) and (DM.TBNfeNFE_TRANSPCNPJ.Value<>'  .   .   /    -  ') then
  begin
    CNPJ:=LimparFormatacao(DM.TBNfeNFE_TRANSPCNPJ.Value);
    CPF:='';
  end else
  begin
    CNPJ:='';
    CPF:=LimparFormatacao(DM.TBNfeNFE_TRANSPCPF.Value);
  end;

  if DM.TBNfeNFE_TRANSPNOME.Value<>'' then
  EmpTransp:=U.Transporta(CNPJ,CPF,DM.TBNfeNFE_TRANSPNOME.Value,LimparFormatacao(DM.TBNfeNFE_TRANSPIE.Value),DM.TBNfeNFE_TRANSPENDERECO.Value,DM.TBNfeNFE_TRANSPCIDADE.Value,DM.TBNfeNFE_TRANSPESTADO.Value);

  if DM.TBNfeNFE_VEICULOPLACA.Value<>'' then
  Veiculo:=U.VeicTransp(LimparFormatacao(DM.TBNfeNFE_VEICULOPLACA.Value),DM.TBNfeNFE_VEICULOPLACAUF.Value,DM.TBNfeNFE_VEICULORNTC.Value);

  if DM.TBNfeNFE_REBOQUEPLACA.Value<>'' then
  Reboque:=U.Reboque(LimparFormatacao(DM.TBNfeNFE_REBOQUEPLACA.Value),DM.TBNfeNFE_REBOQUEPLACAUF.Value,DM.TBNfeNFE_REBOQUERNTC.Value);

  Lacres:='';
  if not DM.TBNfeNFE_LACRES.IsNull then
  Lacres:=U.lacres(DM.TBNfeNFE_LACRES.Value);

  if not DM.TBNfeNFE_VOLUMES.IsNull then
  Volumes:=U.vol(DM.TBNfeNFE_VOLUMES.Value,DM.TBNfeNFE_ESPECIE.Value,DM.TBNfeNFE_MARCA.Value,DM.TBNfeNFE_VOLUMESNUM.Value,DM.TBNfeNFE_PESOLIQ.AsExtended,DM.TBNfeNFE_PESOBRUTO.AsExtended,Lacres);

  Result:=U.transportador2G(
    Copy(DM.TBNfeNFE_FRETE.Value,1,1),
    EmpTransp,
    '',
    Veiculo,
    Reboque,
    '',
    '',
    Volumes
  ); //Omitindo retTransp, vagao, balsa.
end;

function TMontagemNFe.MontarCobranca(const U: NFe_Util_2G_Interface): WideString;
//as parcelas saem do NFE_CONDICAOMEMO (SimularCondicaoNfe): 3 linhas de cabecalho e, em cada parcela, numero (8), vencimento
//dd/mm/aaaa (10) e valor (15, Format('%m')). No Firenet: FormNfe.DBMemo2, que mostra o mesmo campo.
var Duplicatas: WideString;
  ValorDuplicata, Linha: String;
  vDesc, vOrig, vLiq: Currency;
  indPag, I: Integer;
  Linhas: TStringList;
begin
  Duplicatas:='';
  Result:='';

  indPag:=StrToInt(Copy(DM.TBNfeCPG_TIPOPAGAMENTO.Value,1,1));
  if IndPag=0 then //0=a vista, nao informa cobrança.
  Result:='' else
  begin
    if DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value='S' then
    begin
      Linhas:=TStringList.Create;
      try
        Linhas.Text:=DM.TBNfeNFE_CONDICAOMEMO.Value;
        for I:=3 to Linhas.Count-1 do //descarta as 3 primeiras linhas.
        begin
          Linha:=Linhas[I];
          if Trim(Linha)='' then Continue;
          ValorDuplicata:=Trim(Copy(Linha,19,15));
          Duplicatas:=Duplicatas+U.dup(
            Zeros(Trim(Copy(Linha,1,8)),3),
            LerData(Copy(Linha,9,10)),
            LerValorMoeda(ValorDuplicata)
          );
        end;
      finally
        Linhas.Free;
      end;
    end;
    //se o valor do desconto for zero, chama novamente a funcao passando 0.001 para gerar a tag vDesc com valor zerado.
    vDesc:=DM.TBNfeNFE_DESCVALOR.AsExtended;
    vOrig:=DM.TBNfeNFE_VALORTOTAL.AsExtended+vDesc;
    vLiq:=DM.TBNfeNFE_VALORTOTAL.AsExtended;
    if vDesc=0 then vDesc:=0.001;
    if vOrig=0 then vOrig:=0.001;
    if vLiq=0  then  vLiq:=0.001;

    if DM.TBNfeNFE_FINALIDADE.Value<>'2 - NFE COMPLEMENTAR' then
    Result:=U.cobr(IntToStr(DM.TBNfeNFE_CODIGO.Value),vOrig,vDesc,vLiq,Duplicatas);
  end;
end;

function TMontagemNFe.MontarPagamento(const U: NFe_Util_2G_Interface): WideString;
var PagamentoDetalhe: WideString;
  TipoIntegracao, TipoPagamento: String;
  ValorPagto: Currency;
begin
  if (DM.TBNfeNFE_FINALIDADE.Value='3 - NFE DE AJUSTE') or
     (DM.TBNfeNFE_FINALIDADE.Value='4 - DEVOLUCAO DE MERCADORIA') then
  TipoPagamento:='90' else
  TipoPagamento:=Copy(DM.TBNfeCPG_MEIOPAGAMENTO.Value,1,2);

  TipoIntegracao:='';
  if DM.TBNfeCPG_TIPOINTEGRACAO.Value<>'0 - NAO INFORMAR' then
  TipoIntegracao:=Copy(DM.TBNfeCPG_TIPOINTEGRACAO.Value,1,1);

  ValorPagto:=DM.TBNfeNFE_VALORTOTAL.AsExtended;
  if TipoPagamento='90' then ValorPagto:=0;

  PagamentoDetalhe:=U.detPag(
    Copy(DM.TBNfeCPG_TIPOPAGAMENTO.Value,1,1),
    TipoPagamento,
    ValorPagto,
    TipoIntegracao, '', '', ''
  );

  Result:=U.pagamento400(PagamentoDetalhe,0);
end;

function TMontagemNFe.MontarInfoAdicional(const U: NFe_Util_2G_Interface): WideString;
var InfoComplementar: WideString;
begin
  InfoComplementar:=DeleteLineBreaks(DM.TBNfeNFE_INFOCOMPLEMENTAR.Value);
  //se total ICMS crédito SN maior que zero, então insere mensagem sobre permissão de crédito...
  if DM.TBNfeNFE_TOTALICMSCREDSN.AsExtended>0 then
  Result:=U.infAdic2G(
    DeleteLineBreaks(DM.TBNfeNFE_INFOADICFISCO.Value)+' Permite o aproveitamento do credito de ICMS no valor de '+Format('%m',[DM.TBNfeNFE_TOTALICMSCREDSN.AsExtended])+' correspondente '+
    'a aliquota de '+DM.TBNfeNFE_ALIQICMSCREDSN.AsString+'% nos termos do art. 23 da LC 123.',InfoComplementar,'','',''
  ) else
  Result:=U.infAdic2G(DeleteLineBreaks(DM.TBNfeNFE_INFOADICFISCO.Value),InfoComplementar,'','','');
end;

function TMontagemNFe.MontarExportacao(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if DM.TBNfeNFE_EXUFSAIDA.Value<>'' then
  Result:=U.exporta310(DM.TBNfeNFE_EXUFSAIDA.Value,DM.TBNfeNFE_EXLOCAL.Value,'');
end;

function TMontagemNFe.MontarAutXML(const U: NFe_Util_2G_Interface): WideString;
var AutXML: WideString;
begin
  AutXML:='';
  //Autoriza o CNPJ da contabilidade a baixar o XML.
  if (DM.TBEmpresaFOR_CNPJ.Value<>'') and (DM.TBEmpresaFOR_CNPJ.Value<>DM.TBNfeNFE_CNPJ.Value) then
  AutXML:=AutXML+U.autXML(LimparFormatacao(DM.TBEmpresaFOR_CNPJ.Value),'');

  //Autoriza o CNPJ da transportadora a baixar o XML.
  if (DM.TBNfeNFE_TRANSPCNPJ.Value<>'') and (DM.TBNfeNFE_TRANSPCNPJ.Value<>DM.TBNfeNFE_CNPJ.Value) then
  AutXML:=AutXML+U.autXML(LimparFormatacao(DM.TBNfeNFE_TRANSPCNPJ.Value),'');

  Result:=AutXML;
end;

function TMontagemNFe.MontarRespTecnico(const U: NFe_Util_2G_Interface): WideString;
begin
  //responsável técnico pelo software.
  Result:=U.infRespTec('12843516000187','Rogerio','rogeriopett@gmail.com','47991963060','','','');
  //token (hash) gerado em https://updweb.fazenda.pr.gov.br/upd/solicitacao_token_fornecedor. sistema UPD.
  if DM.TBParametrosPAR_CSRT.Value<>'' then
  Result:=U.infRespTec('12843516000187','Rogerio','rogeriopett@gmail.com','47991963060',DM.TBParametrosPAR_CSRTID.Value.ToString,DM.TBParametrosPAR_CSRT.Value,DM.TBNfeNFE_CHAVEACESSO.Value);
end;

function TMontagemNFe.MontarIntermediador(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.infIntermed(
    LimparFormatacao(DM.TBNfeNFE_INTERMEDIADORCNPJ.Value),
    DM.TBNfeNFE_INTERMEDIADORCAD.Value
  );
end;

//###### DETALHAMENTO DOS PRODUTOS #######

function TMontagemNFe.MontarItem(const U: NFe_Util_2G_Interface): WideString;
var IndTot, indBemMovelUsado: Integer;
  ProdutoCodigo, vUnCom, cEAN: String;
  credPresumido, DetExportacao, DI, Rastro: WideString;
begin
  //indtot 0:nao compoe o valor total da nf. 1:compoe o total.
  if (DM.TBNfeItensNFI_COMPOETOTAL.Value='S') or (DM.TBNfeItensNFI_COMPOETOTAL.IsNull) then
  IndTot:=1 else
  IndTot:=0;

  cEAN:='SEM GTIN';
  if DM.TBNfeItensNFI_CODIGOBARRAS.Value<>'' then
  cEAN:=DM.TBNfeItensNFI_CODIGOBARRAS.Value;

  ProdutoCodigo:=IntToStr(DM.TBNfeItensNFI_PRODUTO.Value);
  if (DM.TBParametrosPAR_USARCODIGOFAB.Value='S') and (DM.TBNfeItensNFI_CODIGOFAB.Value<>'') then
  ProdutoCodigo:=DM.TBNfeItensNFI_CODIGOFAB.Value;

  vUnCom:=ValorComPonto(DM.TBNfeItensNFI_VALORUNIT.AsExtended,8); //o campo na funcao nao é float como valor total.

  Rastro:=MontarItemRastro(U);
  DI:=MontarItemDI(U);
  DetExportacao:=MontarItemDetExportacao(U);
  credPresumido:='';
  indBemMovelUsado:=0;

  Result:=U.produtoRTC(
    ProdutoCodigo,
    cEAN,
    DM.TBNfeItensNFI_DESCRICAO.Value,
    DM.TBNfeItensNFI_CLASSFISCAL.Value,
    '', //nve
    DM.TBNfeItensNFI_CEST.Value,
    '',
    '',
    DM.TBNfeItensNFI_BENEFICIO.Value,
    '',
    DM.TBNfeItensNFI_CFOP.Value,
    DM.TBNfeItensNFI_UNIDADE.Value,
    DM.TBNfeItensNFI_QUANTIDADE.AsString,
    vUnCom,
    DM.TBNfeItensNFI_VALORTOTALBRUTO.AsExtended,
    cEAN, //eantrib
    DM.TBNfeItensNFI_UNIDADE.Value,
    DM.TBNfeItensNFI_QUANTIDADE.AsString,
    vUnCom,
    DM.TBNfeItensNFI_VALORFRETE.AsExtended,
    DM.TBNfeItensNFI_VALORSEGURO.AsExtended,
    DM.TBNfeItensNFI_DESCVALOR.AsExtended,
    DM.TBNfeItensNFI_VALORACESSORIAS.AsExtended,
    IndTot,
    DI,
    DetExportacao,
    '',
    DM.TBNfeItensNFI_PEDIDOCLIENTE.Value,
    DM.TBNfeItensNFI_PEDIDOCLIENTEITEM.Value.ToString,
    DM.TBNfeItensNFI_FCI.Value,
    Rastro,
    credPresumido,
    indBemMovelUsado
  );
end;

function TMontagemNFe.MontarItemRastro(const U: NFe_Util_2G_Interface): WideString;
var Q: TFDQuery;
begin
  Result:='';
  if DM.TBNfeItensNFI_LOTE.Value<>'' then
  begin
    Q:=Query;
    try
      Q.SQL.Text:='select LOT_CODIGO, LOT_FABRICACAO, LOT_LOTE, LOT_VALIDADE from LOTES where LOT_PRODUTO=:produto and LOT_CODIGO=:codigo';
      Q.ParamByName('produto').AsInteger:=DM.TBNfeItensNFI_PRODUTO.Value;
      Q.ParamByName('codigo').AsInteger:=StrToInt(DM.TBNfeItensNFI_LOTE.Value);
      Q.Open;
      Result:=U.rastro(
        DM.TBNfeItensNFI_LOTE.Value,
        DM.TBNfeItensNFI_QUANTIDADE.AsExtended,
        Q.FieldByName('LOT_FABRICACAO').AsDateTime,
        Q.FieldByName('LOT_VALIDADE').AsDateTime,
        Q.FieldByName('LOT_LOTE').AsString
      );
    finally
      Q.Free;
    end;
  end;
end;

function TMontagemNFe.MontarItemDetExportacao(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if DM.TBNfeItensNFI_EXDRAWBACK.Value<>'' then
  Result:=U.detExport(
    DM.TBNfeItensNFI_EXDRAWBACK.Value,
    DM.TBNfeItensNFI_EXREGISTRO.Value,
    DM.TBNfeItensNFI_EXCHAVEACESSO.Value,
    FloatToStr(DM.TBNfeItensNFI_EXQUANTIDADE.AsExtended)
  );
end;

function TMontagemNFe.MontarItemDI(const U: NFe_Util_2G_Interface): WideString;
var Adicoes: WideString;
begin
  Result:='';
  Adicoes:='';
  if DM.TBNfeItensNFI_DINUMERO.Value<>'' then //se tiver declaração de importação...
  begin
    //a TBNfeItensAdicoes nao tem MasterSource: o item vai pelo parametro.
    DM.TBNfeItensAdicoes.Close;
    DM.TBNfeItensAdicoes.ParamByName('NFI_CODIGO').AsInteger:=DM.TBNfeItensNFI_CODIGO.Value;
    DM.TBNfeItensAdicoes.Open;
    DM.TBNfeItensAdicoes.First;
    while not DM.TBNfeItensAdicoes.Eof do
    begin
      Adicoes:=Adicoes+U.adi310(
        DM.TBNfeItensAdicoesNFA_NUMERO.Value,
        DM.TBNfeItensAdicoesNFA_SEQUENCIA.Value,
        DM.TBNfeItensAdicoesNFA_FABRICANTE.Value,
        DM.TBNfeItensAdicoesNFA_DESCONTODI.AsExtended,
        DM.TBNfeItensAdicoesNFA_DRAWBACK.Value
      );
      DM.TBNfeItensAdicoes.Next;
    end;
    DM.TBNfeItensAdicoes.Close;
    if Adicoes='' then //o leiaute exige ao menos uma adicao por DI.
    raise Exception.Create('Item '+DM.TBNfeItensNFI_SEQUENCIA.AsString+' ('+DM.TBNfeItensNFI_DESCRICAO.Value+'): a declaração de importação '+
      'precisa de ao menos uma adição (aba Importação do item).');

    Result:=U.DI310(
      DM.TBNfeItensNFI_DINUMERO.Value,
      DateToFBDate(DM.TBNfeItensNFI_DIDATA.Value),
      DM.TBNfeItensNFI_DIDESEMBARACOLOCAL.Value,
      DM.TBNfeItensNFI_DIDESEMBARACOUF.Value,
      DateToFBDate(DM.TBNfeItensNFI_DIDESEMBARACODATA.Value),
      StrToInt(Copy(DM.TBNfeItensNFI_DITRANSPORTE.Value,1,2)),
      DM.TBNfeItensNFI_DIVALORAFRMM.AsExtended,
      StrToInt(Copy(DM.TBNfeItensNFI_DIINTERMEDIO.Value,1,1)),
      LimparFormatacao(DM.TBNfeItensNFI_DICNPJ.Value),
      DM.TBNfeItensNFI_DITERCEIROUF.Value,
      DM.TBNfeItensNFI_DIEXPORTADORCOD.Value,
      Adicoes
    );
  end;
end;
function TMontagemNFe.MontarItemPIS(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.PIS(Zeros(DM.TBNfeItensNFI_CSTPIS.AsString,2), DM.TBNfeItensNFI_BASEPIS.AsExtended, DM.TBNfeItensNFI_ALIQPIS.AsExtended, DM.TBNfeItensNFI_VALORPIS.AsExtended,0,0);
end;

function TMontagemNFe.MontarItemPISST(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if DM.TBNfeItensNFI_ALIQPISST.AsExtended>0 then
  begin
    if DM.TBNfeItensNFI_SOMAPISST.Value='S' then
    Result:=U.PISSTNT2020005(DM.TBNfeItensNFI_BASEPISST.AsExtended,DM.TBNfeItensNFI_ALIQPISST.AsExtended,DM.TBNfeItensNFI_VALORPISST.AsExtended,0,0,1) else
    Result:=U.PISSTNT2020005(DM.TBNfeItensNFI_BASEPISST.AsExtended,DM.TBNfeItensNFI_ALIQPISST.AsExtended,DM.TBNfeItensNFI_VALORPISST.AsExtended,0,0,0);
  end;
end;

function TMontagemNFe.MontarItemCOFINS(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.COFINS(Zeros(DM.TBNfeItensNFI_CSTCOFINS.AsString,2), DM.TBNfeItensNFI_BASECOFINS.AsExtended, DM.TBNfeItensNFI_ALIQCOFINS.AsExtended, DM.TBNfeItensNFI_VALORCOFINS.AsExtended,0,0);
end;

function TMontagemNFe.MontarItemCOFINSST(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if DM.TBNfeItensNFI_ALIQCOFINSST.AsExtended>0 then
  begin
    if DM.TBNfeItensNFI_SOMACOFINSST.Value='S' then
    Result:=U.COFINSSTNT2020005(DM.TBNfeItensNFI_BASECOFINSST.AsExtended,DM.TBNfeItensNFI_ALIQCOFINSST.AsExtended,DM.TBNfeItensNFI_VALORCOFINSST.AsExtended,0,0,1) else
    Result:=U.COFINSSTNT2020005(DM.TBNfeItensNFI_BASECOFINSST.AsExtended,DM.TBNfeItensNFI_ALIQCOFINSST.AsExtended,DM.TBNfeItensNFI_VALORCOFINSST.AsExtended,0,0,0);
  end;
end;

function TMontagemNFe.MontarItemIPI(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.IPI400(
    '',
    '',
    0,
    IntToStr(DM.TBNfeItensNFI_ENQUADRAMENTOIPI.Value), //código de enquadramento legal do IPI.
    Zeros(IntToStr(DM.TBNfeItensNFI_CSTIPI.Value),2),
    DM.TBNfeItensNFI_BASEIPI.AsExtended,
    DM.TBNfeItensNFI_ALIQIPI.AsExtended,
    DM.TBNfeItensNFI_VALORIPI.AsExtended,
    0,
    0
  );
end;

function TMontagemNFe.MontarItemII(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.II(
    DM.TBNfeItensNFI_BASEII.AsExtended,
    DM.TBNfeItensNFI_VALORADUANA.AsExtended,
    DM.TBNfeItensNFI_VALORII.AsExtended,
    DM.TBNfeItensNFI_VALORIOF.AsExtended
  );
end;

function TMontagemNFe.MontarItemISS(const U: NFe_Util_2G_Interface): WideString;
var Incentivo: String;
begin
  if DM.TBNfeItensNFI_INCENTIVOISS.Value='S' then Incentivo:='1' else Incentivo:='2';
  Result:=U.ISSQN310(
    DM.TBNfeItensNFI_BASEISS.AsExtended,
    DM.TBNfeItensNFI_ALIQISS.AsExtended,
    DM.TBNfeItensNFI_VALORISS.AsExtended,
    IntToStr(DM.TBNfeNFE_CIDADECODIGO.Value),
    DM.TBNfeItensNFI_TIPOISS.Value,
    DM.TBNfeItensNFI_VALORISSDEDUCAO.AsExtended,
    DM.TBNfeItensNFI_VALORISSOUTROS.AsExtended,
    DM.TBNfeItensNFI_VALORISSDESCINCOND.AsExtended,
    DM.TBNfeItensNFI_VALORISSDESCCOND.AsExtended,
    DM.TBNfeItensNFI_VALORISSRETENCAO.AsExtended,
    Copy(DM.TBNfeItensNFI_INDICADORISS.Value,1,1),
    DM.TBNfeItensNFI_SERVICOISS.Value,
    IntToStr(DM.TBNfeItensNFI_CIDADEISS.Value),
    IntToStr(DM.TBNfeItensNFI_PAISISS.Value),
    DM.TBNfeItensNFI_PROCESSOISS.Value,
    Incentivo
  );
end;

function TMontagemNFe.MontarItemICMS(const U: NFe_Util_2G_Interface): WideString;
var CSTIcms: String;
  BCFCP, BCFCPST: Currency;
begin
  CSTIcms:=Zeros(DM.TBNfeItensNFI_CSTICMS.Value.ToString,2); //se tem menos de 2 digitos preenche com zero a esquerda.

  BCFCP:=DM.TBNfeItensNFI_BASEICMS.AsExtended;
  if DM.TBNfeItensNFI_ALIQFCP.AsExtended=0 then BCFCP:=0;

  BCFCPST:=DM.TBNfeItensNFI_BASEICMSST.AsExtended;
  if DM.TBNfeItensNFI_ALIQFCPST.AsExtended=0 then BCFCPST:=0;

  if (DM.TBNfeItensNFI_CSTICMS.Value=60) or (DM.TBNfeItensNFI_CSTICMS.Value=500) then
  begin
    Result:=U.icmsEfetNT201805(
      DM.TBNfeItensNFI_ORIGEM.Value, CSTIcms, DM.TBNfeItensNFI_BASEICMSSTRET.AsExtended,
      DM.TBNfeItensNFI_ALIQICMSSTRET.AsExtended, DM.TBNfeItensNFI_VALORICMSSUBSTITUTO.AsExtended,
      DM.TBNfeItensNFI_VALORICMSSTRET.AsExtended, 0, 0, 0, 0, 0, 0, 0, 0, 0
    );
  end else
  begin
    Result:=U.icmsNT2020005(
      DM.TBNfeItensNFI_ORIGEM.Value, CSTIcms, StrToInt(Copy(DM.TBNfeItensNFI_MODICMS.Value,1,1)),
      DM.TBNfeItensNFI_ALIQICMSRED.AsExtended, DM.TBNfeItensNFI_BASEICMS.AsExtended, DM.TBNfeItensNFI_ALIQICMS.AsExtended,
      DM.TBNfeItensNFI_VALORICMS.AsExtended, StrToInt(Copy(DM.TBNfeItensNFI_MODICMSST.Value,1,1)),
      DM.TBNfeItensNFI_ALIQICMSADICST.AsExtended, DM.TBNfeItensNFI_ALIQICMSRED.AsExtended,
      DM.TBNfeItensNFI_BASEICMSST.AsExtended, DM.TBNfeItensNFI_ALIQICMSST.AsExtended, DM.TBNfeItensNFI_VALORICMSST.AsExtended,
      DM.TBNfeItensNFI_BASEICMSSTRET.AsExtended,DM.TBNfeItensNFI_VALORICMSSTRET.AsExtended,0,0,
      StrToInt(Copy(DM.TBNfeItensNFI_DESONERACAO.Value,1,2)),0,DM.TBNfeNFE_ESTADO.Value,
      DM.TBNfeNFE_ALIQICMSCREDSN.AsExtended, DM.TBNfeItensNFI_VALORICMSCREDSN.AsExtended,
      DM.TBNfeItensNFI_VALORICMSDESONERADO.AsExtended, 0, 0, 0, BCFCP, DM.TBNfeItensNFI_ALIQFCP.AsExtended,
      DM.TBNfeItensNFI_VALORFCP.AsExtended, BCFCPST, DM.TBNfeItensNFI_ALIQFCPST.AsExtended,
      DM.TBNfeItensNFI_VALORFCPST.AsExtended, 0, 0, 0, 0, DM.TBNfeItensNFI_ALIQFCP.AsExtended,
      DM.TBNfeItensNFI_VALORFCP.AsExtended, DM.TBNfeItensNFI_VALORFCP.AsExtended,
      DM.TBNfeItensNFI_VALORICMSDESONERADO.AsExtended, StrToInt(Copy(DM.TBNfeItensNFI_DESONERACAO.Value,1,2))
    );
  end;
end;

function TMontagemNFe.MontarItemICMSUFDest(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.ICMSUFDest400(
    DM.TBNfeItensNFI_BASEICMS.AsExtended,
    DM.TBNfeItensNFI_BASEICMS.AsExtended,
    DM.TBNfeItensNFI_ALIQFCP.AsExtended,
    DM.TBNfeItensNFI_ALIQICMSINTER.AsExtended,
    DM.TBNfeItensNFI_ALIQICMS.AsExtended,
    DM.TBNfeItensNFI_ALIQICMSINTERPART.AsExtended,
    DM.TBNfeItensNFI_VALORFCP.AsExtended,
    DM.TBNfeItensNFI_VALORICMSUFDEST.AsExtended,
    DM.TBNfeItensNFI_VALORICMSUFREMET.AsExtended
  );
end;

function TMontagemNFe.MontarItemIS(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if DM.TBNfeItensNFI_VALORIS.AsExtended > 0 then
  Result:=U.IS_(
    DM.TBNfeItensNFI_CSTIS.Value,
    DM.TBNfeItensNFI_CLASSTRIBIS.Value,
    DM.TBNfeItensNFI_BASEIS.AsExtended,
    DM.TBNfeItensNFI_ALIQIS.AsExtended,
    DM.TBNfeItensNFI_ALIQISESP.AsExtended,
    DM.TBNfeItensNFI_UNIDADE.Value,
    DM.TBNfeItensNFI_QUANTIDADE.AsExtended,
    DM.TBNfeItensNFI_VALORIS.AsExtended
  );
end;

function TMontagemNFe.MontarItemIBSCBS(const U: NFe_Util_2G_Interface): WideString;
var gCBSCredPres, gCredPresIBSZFM, gTribCompraGov, gTribRegular, gTributo, gCBS, gIBSCredPres, gIBSUF, gIBSMun: WideString;
  ValorIBS: Extended;
begin
  DM.TBClassTrib.Close;
  DM.TBClassTrib.ParamByName('codigo').AsString:=DM.TBNfeItensNFI_CLASSTRIBIBSCBS.Value;
  DM.TBClassTrib.Open;

  //OBS: a regra fiscal utilizada nao fica gravada nos itens.

  gIBSUF:=U.gIBSUF(
    DM.TBNfeItensNFI_ALIQIBSUF.AsExtended,
    DM.TBNfeItensNFI_ALIQIBSUFDIF.AsExtended,
    DM.TBNfeItensNFI_VALORIBSUFDIF.AsExtended,
    DM.TBNfeItensNFI_VALORIBSUFDEV.AsExtended,
    DM.TBNfeItensNFI_ALIQIBSUFRED.AsExtended,
    DM.TBNfeItensNFI_ALIQIBSUFEFE.AsExtended,
    DM.TBNfeItensNFI_VALORIBSUF.AsExtended
  );

  gIBSMun:=U.gIBSMun(
    DM.TBNfeItensNFI_ALIQIBSMUN.AsExtended,
    DM.TBNfeItensNFI_ALIQIBSMUNDIF.AsExtended,
    DM.TBNfeItensNFI_VALORIBSMUNDIF.AsExtended,
    DM.TBNfeItensNFI_VALORIBSMUNDEV.AsExtended,
    DM.TBNfeItensNFI_ALIQIBSMUNRED.AsExtended,
    DM.TBNfeItensNFI_ALIQIBSMUNEFE.AsExtended,
    DM.TBNfeItensNFI_VALORIBSMUN.AsExtended
  );

  gCBS:=U.gCBS(
    DM.TBNfeItensNFI_ALIQCBS.AsExtended,
    DM.TBNfeItensNFI_ALIQCBSDIF.AsExtended,
    DM.TBNfeItensNFI_VALORCBSDIF.AsExtended,
    DM.TBNfeItensNFI_VALORCBSDEV.AsExtended,
    DM.TBNfeItensNFI_ALIQCBSRED.AsExtended,
    DM.TBNfeItensNFI_ALIQCBSEFE.AsExtended,
    DM.TBNfeItensNFI_VALORCBS.AsExtended
  );

  if DM.TBClassTribCLT_TIPOALIQUOTA.Value='3 - SEM ALIQUOTA' then
  begin
    gIBSUF:=U.gIBSUF(0,0,0,0,0,0,0);
    gIBSMun:=U.gIBSMun(0,0,0,0,0,0,0);
    gCBS:=U.gCBS(0,0,0,0,0,0,0);
  end;

  gTribRegular:='';
  if DM.TBClassTribCLT_TRIBUTACAOREGULAR.Value='S' then
  begin
    gTribRegular:=U.gTribRegular(
      Copy(DM.TBNfeItensNFI_CLASSTRIBIBSCBS.Value,1,3),
      DM.TBNfeItensNFI_CLASSTRIBIBSCBS.Value,
      Decimais(DM.TBNfeItensNFI_ALIQIBSUF.AsExtended * (1-DM.TBNfeItensNFI_ALIQIBSUFRED.AsExtended/100),2), //aliquota efetiva calculada na hora (na tributacao normal nao pode enviar a tag de reducao).
      DM.TBNfeItensNFI_VALORIBSUF.AsExtended,
      Decimais(DM.TBNfeItensNFI_ALIQIBSMUN.AsExtended * (1-DM.TBNfeItensNFI_ALIQIBSMUNRED.AsExtended/100),2),
      DM.TBNfeItensNFI_VALORIBSMUN.AsExtended,
      Decimais(DM.TBNfeItensNFI_ALIQCBS.AsExtended * (1-DM.TBNfeItensNFI_ALIQCBSRED.AsExtended/100),2),
      DM.TBNfeItensNFI_VALORCBS.AsExtended
    );
  end;

  gIBSCredPres:='';
  gCBSCredPres:='';

  gTribCompraGov:='';
  if DM.TBNfeNFE_GOVERNAMENTAL.Value<>'0 - NENHUM' then
  begin
    gTribCompraGov:=U.gCompraGov(
      StrToInt(Copy(DM.TBNfeNFE_GOVERNAMENTAL.Value,1,1)),
      DM.TBNfeNFE_GOVERNAMENTALALIQRED.AsExtended,
      StrToInt(Copy(DM.TBNfeNFE_GOVERNAMENTALOP.Value,1,1))
    );
  end;

  if DM.TBClassTribCLT_TIPOALIQUOTA.Value='3 - SEM ALIQUOTA' then
  ValorIBS:=0 else
  ValorIBS:=DM.TBNfeItensNFI_VALORIBS.AsExtended;

  gTributo:=U.gIBSCBS(
    DM.TBNfeItensNFI_BASEIBSCBS.AsExtended,
    gIBSUF,
    gIBSMun,
    ValorIBS,
    gCBS,
    gTribRegular,
    gIBSCredPres,
    gCBSCredPres,
    gTribCompraGov
  );

  gCredPresIBSZFM:='';

  Result:=U.IBSCBS(
    DM.TBNfeItensNFI_CSTIBSCBS.Value,
    DM.TBNfeItensNFI_CLASSTRIBIBSCBS.Value,
    gTributo,
    gCredPresIBSZFM
  );
end;

function TMontagemNFe.MontarItemImposto(const U: NFe_Util_2G_Interface; ICMS, IPI, II, PIS, PISST, COFINS, COFINSST, ISS, ICMSUFDest, IS_, IBSCBS: WideString): WideString;
begin
  Result:='';
  if DM.TBNfeItensNFI_TIPO.Value='P' then
  begin
    //Só informa o grupo ICMSUFDest se for operação interestadual e se for nota de saida. Nota de devolução não informa.
    if (DM.TBNfeNFE_ESTADO.Value<>DM.TBEmpresaEMP_ESTADO.Value) and (DM.TBNfeItensNAT_INFORMADIFAL.Value='S') then
    Result:=U.impostoRTC(DM.TBNfeItensNFI_VALORTRIBUTOS.AsExtended,ICMS,IPI,II,PIS,PISST,COFINS,COFINSST,'',ICMSUFDest,IS_,IBSCBS) else
    Result:=U.impostoRTC(DM.TBNfeItensNFI_VALORTRIBUTOS.AsExtended,ICMS,IPI,II,PIS,PISST,COFINS,COFINSST,'','',IS_,IBSCBS);
  end else
  if DM.TBNfeItensNFI_TIPO.Value='S' then
  Result:=U.impostoRTC(
    DM.TBNfeItensNFI_VALORTRIBUTOS.AsExtended,
    ICMS,
    IPI,
    II,
    PIS,
    PISST,
    COFINS,
    COFINSST,
    ISS,
    ICMSUFDest,
    IS_,
    IBSCBS
  );
end;

//###### OPERACOES #######

function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op enviar: NFE_CODIGO. EnviarNFeSincrono1Click + EnviarNFeSincronoRTC do Firenet: monta o XML, assina e envia (sincrono), grava os
//XMLs na pasta do mes (<chave>-env-lot.xml, -NFe.xml e -procNFe.xml) e, autorizada, grava o protocolo.
//Devolve {CSTAT, MOTIVO, PROTOCOLO, PROTOCOLODH, AUTORIZADA (S/N), ERROS (motivos da rejeicao traduzidos), NFE (a nota)}.
var
  M: TMontagemNFe;
  U: NFe_Util_2G_Interface;
  cStat: Integer;
  XMLNFE, XMLNFEAss, ProcNFe, MsgDados, RetWS, MsgResultado, Protocolo, ProtocoloDH: WideString;
  NFE_CODIGO: Integer;
  Pasta, Chave, Certificado, Apelido: String;
  Retorno: TJSONObject;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'(enviar) '+NFE_CODIGO.ToString+' por '+Apelido);

    AbrirNfe(DM,NFE_CODIGO);

    //ValidarNFe do Firenet.
    if DM.TBNfeItens.IsEmpty                   then raise Exception.Create('Esta NFe não contém itens.');
    if Trim(DM.TBNfeNFE_CHAVEACESSO.Value) = '' then raise Exception.Create('NFe sem chave de acesso. Use Recriar chave de acesso.');
    if DM.TBNfeNFE_STATUS.Value = 'F'          then raise Exception.Create('NFe já finalizada.');
    if DM.TBNfeNFE_STATUS.Value = 'C'          then raise Exception.Create('NFe cancelada.');
    if DM.TBNfeNFE_STATUS.Value = 'I'          then raise Exception.Create('NFe inutilizada.');
    if Trim(DM.TBNfeNFE_PROTOCOLO.Value) <> '' then raise Exception.Create('NFe já autorizada.');
    if DM.TBParametrosPAR_REFORMATRIBUTARIA.Value<>'S' then
    raise Exception.Create('O envio pelo Angus usa o leiaute da reforma tributária. Ative a reforma tributária nos parâmetros (PAR_REFORMATRIBUTARIA).');

    Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
    Pasta:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value);
    if not ForceDirectories(Pasta) then
    raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFe no servidor.');
    Certificado:=NomeCertificadoFlexDocs(DM);

    XMLNFEAss:='';
    ProcNFe:='';
    MsgDados:='';
    RetWS:='';
    MsgResultado:='';
    Protocolo:='';
    ProtocoloDH:='';
    cStat:=0;

    IniciarCOM;
    try
      //montagem do XML.
      M:=TMontagemNFe.Create(DM);
      try
        XMLNFE:=M.MontarXMLNFe;
      finally
        M.Free;
      end;
      XMLNFE:=RemoveAcentosXML(XMLNFE);

      //envio sincrono.
      U:=CoUtil.Create;
      try
        ProcNFe:=U.EnviaNFSincrono(
          DM.TBParametrosPAR_SIGLAWS.Value, XMLNFE,
          Certificado,
          DM.TBParametrosPAR_VERSAOXML.Value,
          MsgDados, RetWS, cStat, MsgResultado, Protocolo, ProtocoloDH,
          XMLNFEAss, ProxyNFe(DM),
          DM.TBParametrosPAR_PROXYUSER.Value,
          DM.TBParametrosPAR_PROXYPASSWORD.Value,
          DM.TBParametrosPAR_LICENCADLL.Value
        );
      finally
        U:=nil;
      end;
    finally
      FinalizarCOM;
    end;
    FormMain.Logar(PrefixLog+'(enviar) '+NFE_CODIGO.ToString+' retorno '+cStat.ToString+' - '+String(MsgResultado));

    //GravarArquivos do Firenet.
    if MsgDados<>'' then
    SalvarArquivo(Pasta+Chave+'-env-lot.xml',MsgDados) else
    SalvarArquivo(Pasta+Chave+'-env-lot.xml',XMLNFE);
    if ProcNFe<>'' then
    begin
      SalvarArquivo(Pasta+Chave+'-NFe.xml',XMLNFEAss);
      SalvarArquivo(Pasta+Chave+'-procNFe.xml',ProcNFe);

      //AtualizarProtocoloNFe do Firenet.
      DM.TBNfe.Edit;
      DM.TBNfeNFE_PROTOCOLO.Value  :=Protocolo;
      DM.TBNfeNFE_PROTOCOLODH.Value:=ProtocoloDH;
      DM.TBNfeNFE_CONSULTADA.Value :='F';
      DM.TBNfe.Post;
    end;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('CSTAT',TJSONNumber.Create(cStat));
    Retorno.AddPair('MOTIVO',String(MsgResultado));
    Retorno.AddPair('PROTOCOLO',String(Protocolo));
    Retorno.AddPair('PROTOCOLODH',String(ProtocoloDH));
    if ProcNFe<>'' then Retorno.AddPair('AUTORIZADA','S') else Retorno.AddPair('AUTORIZADA','N');
    if cStat<>100 then Retorno.AddPair('ERROS',TraduzirErroSchemaSEFAZ(MsgResultado)) else Retorno.AddPair('ERROS','');
    DM.TBNfe.Close;
    DM.TBNfe.Open;
    Retorno.AddPair('NFE',DM.TBNfe.ToJSONObject);
    Result:=RetornoOK(Retorno);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Consultar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op consultar: NFE_CODIGO. ConsultarNFe1Click do Firenet (ConsultaNF2G pela chave). Devolve {CODIGO, MOTIVO, CSTAT, PROTOCOLO,
//PROTOCOLODH} (os tres ultimos lidos do retorno da SEFAZ, quando vierem).
var
  U: NFe_Util_2G_Interface;
  DadosMsg, RetWS, MsgResultado: WideString;
  Certificado: String;
  I: Integer;
  Retorno: TJSONObject;
begin
  try
    FormMain.Logar(PrefixLog+'(consultar) '+Req.ContentFields.Field('NFE_CODIGO').AsString);
    AbrirNfe(DM,SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString));
    if Trim(DM.TBNfeNFE_CHAVEACESSO.Value)='' then
    raise Exception.Create('NFe sem chave de acesso.');
    Certificado:=NomeCertificadoFlexDocs(DM);
    DadosMsg:='';
    RetWS:='';
    MsgResultado:='';
    IniciarCOM;
    try
      U:=CoUtil.Create;
      try
        I:=U.ConsultaNF2G(DM.TBParametrosPAR_SIGLAWS.Value,
                          StrToInt(DM.TBParametrosPAR_TIPOAMBIENTE.Value),
                          Certificado,
                          DM.TBParametrosPAR_VERSAOXML.Value,
                          DadosMsg,
                          RetWS,
                          MsgResultado,
                          Trim(DM.TBNfeNFE_CHAVEACESSO.Value),
                          ProxyNFe(DM),
                          DM.TBParametrosPAR_PROXYUSER.Value,
                          DM.TBParametrosPAR_PROXYPASSWORD.Value);
      finally
        U:=nil;
      end;
    finally
      FinalizarCOM;
    end;
    if I<=0 then
    raise Exception.Create('Nenhum retorno obtido. Código retorno: '+IntToStr(I)+'. '+String(MsgResultado));

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('CODIGO',TJSONNumber.Create(I));
    Retorno.AddPair('MOTIVO',String(MsgResultado));
    Retorno.AddPair('CSTAT',TagXML(RetWS,'cStat'));
    Retorno.AddPair('PROTOCOLO',TagXML(RetWS,'nProt'));
    Retorno.AddPair('PROTOCOLODH',TagXML(RetWS,'dhRecbto'));
    Result:=RetornoOK(Retorno);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(consultar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function InformarProtocolo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op protocolo: NFE_CODIGO, PROTOCOLO e DATAHORA (dd/mm/aaaa hh:mm:ss-ff:ff, 18 digitos). FormNfeProtocolo do Firenet: grava o
//protocolo de autorizacao informado a mao (ex.: autorizada e sem retorno). Devolve a nota.
var
  Aux, Protocolo, ProtocoloDH: String;
begin
  try
    AbrirNfe(DM,SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(protocolo) '+DM.TBNfeNFE_CODIGO.AsString+' por '+ApelidoUsuario(Req));
    if DM.TBNfeNFE_STATUS.Value='F' then raise Exception.Create('Esta NFe já foi finalizada.');
    if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('Esta NFe já está cancelada.');
    if (DM.TBNfeNFE_STATUS.Value='A') and (Trim(DM.TBNfeNFE_PROTOCOLO.Value)<>'') then raise Exception.Create('Esta NFe já tem o protocolo informado.');

    Protocolo:=Trim(Req.ContentFields.Field('PROTOCOLO').AsString);
    Aux:='';
    for var C in Protocolo do if CharInSet(C,['0'..'9']) then Aux:=Aux+C;
    if Aux='' then raise Exception.Create('Informe o número do protocolo.');
    Protocolo:=Aux;

    Aux:='';
    for var C in Req.ContentFields.Field('DATAHORA').AsString do if CharInSet(C,['0'..'9']) then Aux:=Aux+C;
    if Length(Aux)<>18 then
    raise Exception.Create('Data e hora do protocolo inválida. Informe neste formato: DD/MM/AAAA HH:MM:SS-FF:FF (dia, mês, ano, hora, minuto, segundo e fuso horário).');

    ProtocoloDH:=Copy(Aux,5,4)+'-';             //Ano.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,3,2)+'-';  //Mes.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,1,2)+'T';  //Dia.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,9,2)+':';  //Hora.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,11,2)+':'; //Minuto.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,13,2)+'-'; //Segundo.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,15,2)+':'; //Fuso Hora.
    ProtocoloDH:=ProtocoloDH+Copy(Aux,17,2);     //Fuso Minuto.

    DM.TBNfe.Edit;
    DM.TBNfeNFE_PROTOCOLO.Value:=Protocolo;
    DM.TBNfeNFE_PROTOCOLODH.Value:=ProtocoloDH;
    DM.TBNfe.Post;

    Result:=RetornoOK(DM.TBNfe.ToJSONObject);

  except on ex:Exception do
    begin
      if DM.TBNfe.State in [dsEdit,dsInsert] then DM.TBNfe.Cancel;
      FormMain.Logar(PrefixLog+'(protocolo) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function RecriarProcNFe(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op recriarprocnfe: NFE_CODIGO. RecriarArquivoXMLprocNFe1Click do Firenet: com o <chave>-NFe.xml (assinado) da pasta, busca o
//protocolo na SEFAZ (CriaProcNFe2G) e grava o <chave>-procNFe.xml; se a nota nao tem protocolo, grava. Devolve {MOTIVO, PROTOCOLO, NFE}.
var
  U: NFe_Util_2G_Interface;
  NFeAssinada, ProcNFe, CancNFe, MsgResultado, Protocolo: WideString;
  Resultado: Integer;
  Pasta, Chave, Arquivo, Certificado, S, ProtocoloDH: String;
  Retorno: TJSONObject;
begin
  try
    AbrirNfe(DM,SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(recriarprocnfe) '+DM.TBNfeNFE_CODIGO.AsString+' por '+ApelidoUsuario(Req));
    Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
    Pasta:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value);
    Arquivo:=Pasta+Chave+'-NFe.xml';
    if (Chave='') or not TFile.Exists(Arquivo) then
    raise Exception.Create('O arquivo XML dessa NFe (<chave>-NFe.xml) não foi encontrado no servidor.');

    NFeAssinada:=TFile.ReadAllText(Arquivo,TEncoding.UTF8);
    Certificado:=NomeCertificadoFlexDocs(DM);
    Protocolo:='';
    CancNFe:='';
    MsgResultado:='';
    Resultado:=0;
    IniciarCOM;
    try
      U:=CoUtil.Create;
      try
        ProcNFe:=U.CriaProcNFe2G(DM.TBParametrosPAR_SIGLAWS.Value,
                                 NFeAssinada,
                                 Protocolo,
                                 CancNFe,
                                 Resultado,
                                 Certificado,
                                 MsgResultado,
                                 ProxyNFe(DM),
                                 DM.TBParametrosPAR_PROXYUSER.Value,
                                 DM.TBParametrosPAR_PROXYPASSWORD.Value);
      finally
        U:=nil;
      end;
    finally
      FinalizarCOM;
    end;
    if (Resultado<>6201) and (Resultado<>6216) and (Resultado<>6217) then
    raise Exception.Create('Falha na chamada do WS... '+String(MsgResultado));

    SalvarArquivo(Pasta+Chave+'-procNFe.xml',ProcNFe);

    if (Trim(DM.TBNfeNFE_PROTOCOLO.Value)='') and (Protocolo<>'') then
    begin
      DM.TBNfe.Edit;
      DM.TBNfeNFE_PROTOCOLO.Value:=Copy(Protocolo,1,Pos(' ',Protocolo)-1);
      //formata o protocolodh igual ao que volta no envio.
      S:=Protocolo;
      Delete(S,1,Pos(' ',S));
      ProtocoloDH:=Copy(S,7,4);
      ProtocoloDH:=ProtocoloDH+'-'+Copy(S,4,2);
      ProtocoloDH:=ProtocoloDH+'-'+Copy(S,1,2);
      ProtocoloDH:=ProtocoloDH+'T'+Copy(S,Pos(' ',S)+1,Length(S));
      DM.TBNfeNFE_PROTOCOLODH.Value:=ProtocoloDH;
      DM.TBNfeNFE_CONSULTADA.Value:='F';
      DM.TBNfe.Post;
    end;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('MOTIVO',String(MsgResultado));
    Retorno.AddPair('PROTOCOLO',String(Protocolo));
    Retorno.AddPair('NFE',DM.TBNfe.ToJSONObject);
    Result:=RetornoOK(Retorno);

  except on ex:Exception do
    begin
      if DM.TBNfe.State in [dsEdit,dsInsert] then DM.TBNfe.Cancel;
      FormMain.Logar(PrefixLog+'(recriarprocnfe) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
