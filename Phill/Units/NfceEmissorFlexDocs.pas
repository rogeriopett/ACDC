//Atualizacoes:
//2026.12.11 - Criada: emissor da NFC-e pela NFe_Util da FlexDocs (COM), no lugar do ACBr (troca na CriarEmissorNfce do NfceEmissor).
//             Montagem = a da NF-e do Phill (NfeEmissao, leiaute da reforma tributaria) adaptada ao modelo 65; assinatura e QR Code
//             pelo AssinarNFCe400 (CSC dos parametros); envio sincrono, emissao off-line, transmissao da off-line, consulta,
//             cancelamento, inutilizacao e status do servico.
//2026.12.11 - URLs do QR Code e da consulta por UF e ambiente (UrlsNfce; antes iam vazias e a NFe_Util dava "Referencia de objeto
//             nao definida") e a etapa da emissao na mensagem de erro (FEtapa).
unit NfceEmissorFlexDocs;

//##############################################################################
// Diferencas da NF-e (NfeEmissao):                                           //
// - modelo 65, tpImp 4 (DANFCE), consumidor final, sem dhSaiEnt, sem         //
//   transporte (modFrete 9), sem cobranca, sem DI/exportacao/rastro;         //
// - destinatario so com CPF/CNPJ (consumidor final sem documento: sem dest); //
// - pagamentos: uma detPag por forma usada (NFCEPAGAMENTOS) e o troco;       //
// - assinatura pelo AssinarNFCe400 (gera o infNFeSupl com o QR Code e a URL  //
//   de consulta); o XML assinado vai para o EnviaNFSincrono;                 //
// - ambiente PAR_TIPOAMBIENTENFCE e CSC PAR_NFCECSC/PAR_NFCECSCID (ou os de  //
//   homologacao);                                                            //
// - URLs do QR Code e da consulta pela chave: tabela por UF e ambiente       //
//   (UrlsNfce, tirada do ACBrNFeServicos.ini do ACBr: URL-QRCode e           //
//   URL-ConsultaNFCe_2.00); o Parametros.ini, secao [NFCE] (URLQRCODE,       //
//   URLCONSULTA, URLQRCODEHOM, URLCONSULTAHOM), substitui a tabela;          //
// - os erros dizem a etapa (a funcao da NFe_Util) em que aconteceram.        //
// Falha de comunicacao (vira contingencia): o XML foi montado e assinado, e  //
// a SEFAZ nao devolveu nada (RetWS vazio).                                   //
//##############################################################################

interface

uses System.SysUtils, System.Classes, DataModFirenet, NfceEmissor, NFe_Util_2G_TLB;

type
  TNfceEmissorFlexDocs = class(TNfceEmissor)
  private
    FOffline: Boolean;
    FJustificativa: String;
    FEntrada: TDateTime;
    FEtapa: String;
    function Pasta(Emissao: TDate): String;
    function Ambiente: Integer;
    function MontarIdentificacao(const U: NFe_Util_2G_Interface): WideString;
    function MontarEmitente(const U: NFe_Util_2G_Interface): WideString;
    function MontarDestinatario(const U: NFe_Util_2G_Interface): WideString;
    function MontarProdutos(const U: NFe_Util_2G_Interface): WideString;
    function MontarItem(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemICMS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemPIS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemPISST(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemCOFINS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemCOFINSST(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemIS(const U: NFe_Util_2G_Interface): WideString;
    function MontarItemIBSCBS(const U: NFe_Util_2G_Interface): WideString;
    function MontarTotais(const U: NFe_Util_2G_Interface): WideString;
    function MontarPagamento(const U: NFe_Util_2G_Interface): WideString;
    function MontarInfoAdicional(const U: NFe_Util_2G_Interface): WideString;
    function MontarAutXML(const U: NFe_Util_2G_Interface): WideString;
    function MontarRespTecnico(const U: NFe_Util_2G_Interface): WideString;
    function MontarXML: WideString;
    function Assinar(const XML: WideString; out QRCode: String): WideString;
    function EnviarAssinado(const XMLAssinado: WideString; const Arquivo: String): TNfceRetorno;
  public
    function Enviar: TNfceRetorno; override;
    function GerarOffline(const Justificativa: String; Entrada: TDateTime): TNfceRetorno; override;
    function TransmitirOffline(Emissao: TDate; const Chave: String): TNfceRetorno; override;
    function Consultar(Emissao: TDate; const Chave: String): TNfceRetorno; override;
    function Cancelar(Emissao: TDate; const Chave, Protocolo, Justificativa: String): TNfceRetorno; override;
    function Inutilizar(Emissao: TDate; const ArquivoBase: String; Modelo, Serie, NumeroInicial, NumeroFinal: Integer;
      const Justificativa: String): TNfceRetorno; override;
    function StatusServico: TNfceRetorno; override;
  end;

implementation
uses System.IOUtils, System.IniFiles, System.RegularExpressions, Funcoes, NfeComum, NfceComum;

//###### AUXILIARES #######

function Zeros(const Texto: String; Tamanho: Integer): String;
begin
  Result:=Texto;
  while Length(Result)<Tamanho do Result:='0'+Result;
end;

function SomaST(const Valor: String): Integer;
//indSomaPISST/indSomaCOFINSST: 1 = o valor soma no total da nota.
begin
  if Valor='S' then Result:=1 else Result:=0;
end;

function UTC(Data: TDate; Hora: TTime; const Fuso: String): String;
begin
  Result:=FormatDateTime('yyyy"-"mm"-"dd',Data)+'T'+FormatDateTime('hh":"nn":"ss',Hora)+Fuso;
end;

function DeleteLineBreaks(const S: String): String;
begin
  Result:=Trim(S.Replace(#13,' ').Replace(#10,' '));
end;

function RemoveAcentosXML(const Str: String): String;
//RemoveAcentosXML do Funcoes1 do Firenet.
const
  ComAcento='áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑºª';
  SemAcento='aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCNoa';
var X, P: Integer;
begin
  Result:=Str;
  for X:=1 to Length(Result) do
  begin
    P:=Pos(Result[X],ComAcento);
    if P>0 then Result[X]:=SemAcento[P];
  end;
end;

function ValorComPonto(Valor: Extended; Decs: Integer): String;
var FSPonto: TFormatSettings;
begin
  FSPonto:=TFormatSettings.Create;
  FSPonto.DecimalSeparator:='.';
  FSPonto.ThousandSeparator:=#0;
  Result:=FormatFloat('0.'+StringOfChar('0',Decs),Decimais(Valor,Decs),FSPonto);
end;

function TagXML(const XML, Tag: String): String;
//conteudo da primeira <Tag> do XML (com ou sem prefixo).
var M: TMatch;
begin
  M:=TRegEx.Match(XML,'<(?:\w+:)?'+Tag+'(?:\s[^>]*)?>(.*?)</(?:\w+:)?'+Tag+'>',[roSingleLine]);
  if M.Success then Result:=M.Groups[1].Value else Result:='';
end;

procedure SalvarArquivo(const FileName, Conteudo: String);
//UTF-8 sem BOM.
begin
  TFile.WriteAllBytes(FileName,TEncoding.UTF8.GetBytes(Conteudo));
end;

procedure UrlsNfce(const UF: String; Producao: Boolean; out URLQRCode, URLConsulta: String);
//URL do QR Code (URL-QRCode) e da consulta pela chave (URL-ConsultaNFCe_2.00, ou URL-ConsultaNFCe) das secoes NFCe_<UF>_P/H do
//ACBrNFeServicos.ini do ACBr (versao de 21/10/2026). Atualize aqui se a SEFAZ da UF mudar a URL, ou use o [NFCE] do Parametros.ini.
const
  Tabela: array[0..53] of String = (
    'ACP|http://www.sefaznet.ac.gov.br/nfce/qrcode|www.sefaznet.ac.gov.br/nfce/consulta',
    'ACH|http://www.hml.sefaznet.ac.gov.br/nfce/qrcode|www.sefaznet.ac.gov.br/nfce/consulta',
    'ALP|http://nfce.sefaz.al.gov.br/QRCode/consultarNFCe.jsp|www.sefaz.al.gov.br/nfce/consulta',
    'ALH|http://nfce.sefaz.al.gov.br/QRCode/consultarNFCe.jsp|www.sefaz.al.gov.br/nfce/consulta',
    'AMP|http://sistemas.sefaz.am.gov.br/nfceweb/consultarNFCe.jsp|www.sefaz.am.gov.br/nfce/consulta',
    'AMH|http://homnfce.sefaz.am.gov.br/nfceweb/consultarNFCe.jsp|www.sefaz.am.gov.br/nfce/consulta',
    'APP|https://www.sefaz.ap.gov.br/nfce/nfcep.php|www.sefaz.ap.gov.br/nfce/consulta',
    'APH|https://www.sefaz.ap.gov.br/nfcehml/nfce.php|www.sefaz.ap.gov.br/nfce/consulta',
    'BAP|http://nfe.sefaz.ba.gov.br/servicos/nfce/modulos/geral/NFCEC_consulta_chave_acesso.aspx|http://www.sefaz.ba.gov.br/nfce/consulta',
    'BAH|http://hnfe.sefaz.ba.gov.br/servicos/nfce/modulos/geral/NFCEC_consulta_chave_acesso.aspx|http://hinternet.sefaz.ba.gov.br/nfce/consulta',
    'CEP|http://nfce.sefaz.ce.gov.br/pages/ShowNFCe.html|www.sefaz.ce.gov.br/nfce/consulta',
    'CEH|http://nfceh.sefaz.ce.gov.br/pages/ShowNFCe.html|www.sefaz.ce.gov.br/nfce/consulta',
    'DFP|http://www.fazenda.df.gov.br/nfce/qrcode|www.fazenda.df.gov.br/nfce/consulta',
    'DFH|http://dec.fazenda.df.gov.br/ConsultarNFCe.aspx|www.fazenda.df.gov.br/nfce/consulta',
    'ESP|http://app.sefaz.es.gov.br/ConsultaNFCe/qrcode.aspx|www.sefaz.es.gov.br/nfce/consulta',
    'ESH|http://homologacao.sefaz.es.gov.br/ConsultaNFCe/qrcode.aspx|www.sefaz.es.gov.br/nfce/consulta',
    'GOP|https://nfeweb.sefaz.go.gov.br/nfeweb/sites/nfce/danfeNFCe|http://www.sefaz.go.gov.br/nfce/consulta',
    'GOH|https://nfewebhomolog.sefaz.go.gov.br/nfeweb/sites/nfce/danfeNFCe|http://www.nfce.go.gov.br/post/ver/214413/consulta-nfc-e-homologacao',
    'MAP|http://www.nfce.sefaz.ma.gov.br/portal/consultarNFCe.jsp|www.sefaz.ma.gov.br/nfce/consulta',
    'MAH|http://www.hom.nfce.sefaz.ma.gov.br/portal/consultarNFCe.jsp|www.sefaz.ma.gov.br/nfce/consulta',
    'MGP|https://portalsped.fazenda.mg.gov.br/portalnfce/sistema/qrcode.xhtml|https://portalsped.fazenda.mg.gov.br/portalnfce',
    'MGH|https://portalsped.fazenda.mg.gov.br/portalnfce/sistema/qrcode.xhtml|https://hportalsped.fazenda.mg.gov.br/portalnfce',
    'MSP|http://www.dfe.ms.gov.br/nfce/qrcode|http://www.dfe.ms.gov.br/nfce/consulta',
    'MSH|http://www.dfe.ms.gov.br/nfce/qrcode|http://www.dfe.ms.gov.br/nfce/consulta',
    'MTP|http://www.sefaz.mt.gov.br/nfce/consultanfce|http://www.sefaz.mt.gov.br/nfce/consultanfce',
    'MTH|http://homologacao.sefaz.mt.gov.br/nfce/consultanfce|http://homologacao.sefaz.mt.gov.br/nfce/consultanfce',
    'PAP|https://appnfc.sefa.pa.gov.br/portal/view/consultas/nfce/nfceForm.seam|www.sefa.pa.gov.br/nfce/consulta',
    'PAH|https://appnfc.sefa.pa.gov.br/portal-homologacao/view/consultas/nfce/nfceForm.seam|www.sefa.pa.gov.br/nfce/consulta',
    'PBP|http://www.sefaz.pb.gov.br/nfce|www.sefaz.pb.gov.br/nfce/consulta',
    'PBH|http://www.sefaz.pb.gov.br/nfcehom|www.receita.pb.gov.br/nfcehom',
    'PEP|http://nfce.sefaz.pe.gov.br/nfce-web/consultarNFCe|nfce.sefaz.pe.gov.br/nfce/consulta',
    'PEH|http://nfcehomolog.sefaz.pe.gov.br/nfce-web/consultarNFCe|nfce.sefaz.pe.gov.br/nfce/consulta',
    'PIP|http://webas.sefaz.pi.gov.br/nfceweb/consultarNFCe.jsf|www.sefaz.pi.gov.br/nfce/consulta',
    'PIH|http://webas.sefaz.pi.gov.br/nfceweb-homologacao/consultarNFCe.jsf|www.sefaz.pi.gov.br/nfce/consulta',
    'PRP|http://www.dfeportal.fazenda.pr.gov.br/dfe-portal/rest/servico/consultaNFCe|http://www.fazenda.pr.gov.br/nfce/consulta',
    'PRH|http://www.dfeportal.fazenda.pr.gov.br/dfe-portal/rest/servico/consultaNFCe|http://www.fazenda.pr.gov.br/nfce/consulta',
    'RJP|https://consultadfe.fazenda.rj.gov.br/consultaNFCe/QRCode|www.fazenda.rj.gov.br/nfce/consulta',
    'RJH|https://consultadfe.fazenda.rj.gov.br/consultaNFCe/QRCode|www.fazenda.rj.gov.br/nfce/consulta',
    'RNP|https://nfce.sefaz.rn.gov.br/consultarNFCe.aspx|https://nfce.sefaz.rn.gov.br/portalDFE/NFCe/ConsultaNFCe.aspx',
    'RNH|https://hom.nfce.sefaz.rn.gov.br/consultarNFCe.aspx|https://hom.nfce.sefaz.rn.gov.br/portalDFE/NFCe/ConsultaNFCe.aspx',
    'ROP|http://www.nfce.sefin.ro.gov.br/consultanfce/consulta.jsp|www.sefin.ro.gov.br/nfce/consulta',
    'ROH|http://www.nfce.sefin.ro.gov.br/consultanfce/consulta.jsp|www.sefin.ro.gov.br/nfce/consulta',
    'RRP|https://www.sefaz.rr.gov.br/nfce/servlet/qrcode|www.sefaz.rr.gov.br/nfce/consulta',
    'RRH|http://200.174.88.103:8080/nfce/servlet/qrcode|www.sefaz.rr.gov.br/nfce/consulta',
    'RSP|https://www.sefaz.rs.gov.br/NFCE/NFCE-COM.aspx|www.sefaz.rs.gov.br/nfce/consulta',
    'RSH|https://www.sefaz.rs.gov.br/NFCE/NFCE-COM.aspx|www.sefaz.rs.gov.br/nfce/consulta',
    'SCP|https://sat.sef.sc.gov.br/nfce/consulta?p=|https://sat.sef.sc.gov.br/nfce/consulta',
    'SCH|https://hom.sat.sef.sc.gov.br/nfce/consulta?p=|https://hom.sat.sef.sc.gov.br/nfce/consulta',
    'SEP|http://www.nfce.se.gov.br/portal/consultarNFCe.jsp|http://www.nfce.se.gov.br/nfce/consulta',
    'SEH|http://www.hom.nfe.se.gov.br/portal/consultarNFCe.jsp|http://www.hom.nfe.se.gov.br/nfce/consulta',
    'SPP|https://www.nfce.fazenda.sp.gov.br/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx|https://www.nfce.fazenda.sp.gov.br/NFCeConsultaPublica/Paginas/ConsultaPublica.aspx',
    'SPH|https://www.homologacao.nfce.fazenda.sp.gov.br/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx|https://www.homologacao.nfce.fazenda.sp.gov.br/NFCeConsultaPublica/Paginas/ConsultaPublica.aspx',
    'TOP|http://apps.sefaz.to.gov.br/portal-nfce/qrcodeNFCe|www.sefaz.to.gov.br/nfce/consulta',
    'TOH|http://apps.sefaz.to.gov.br/portal-nfce-homologacao/qrcodeNFCe|http://homologacao.sefaz.to.gov.br/nfce/consulta.jsf'
  );
var
  Chave: String;
  i: Integer;
  Partes: TArray<String>;
begin
  URLQRCode:='';
  URLConsulta:='';
  if Producao then Chave:=UpperCase(Trim(UF))+'P|' else Chave:=UpperCase(Trim(UF))+'H|';
  for i:=Low(Tabela) to High(Tabela) do
    if Tabela[i].StartsWith(Chave) then
    begin
      Partes:=Tabela[i].Split(['|']);
      URLQRCode:=Partes[1];
      URLConsulta:=Partes[2];
      Exit;
    end;
end;

function LerIni(const Chave: String): String;
var Ini: TIniFile;
begin
  Ini:=TIniFile.Create(ExtractFilePath(ParamStr(0))+'Parametros.ini');
  try
    Result:=Trim(Ini.ReadString('NFCE',Chave,''));
  finally
    Ini.Free;
  end;
end;

{ TNfceEmissorFlexDocs }

function TNfceEmissorFlexDocs.Pasta(Emissao: TDate): String;
begin
  Result:=PastaNfce(FEmpresa,Emissao);
  if not ForceDirectories(Result) then
  raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFC-e.');
end;

function TNfceEmissorFlexDocs.Ambiente: Integer;
//1 producao, 2 homologacao (PAR_TIPOAMBIENTENFCE).
begin
  FDM.AbrirEmpresaParametros;
  Result:=StrToIntDef(Copy(Trim(FDM.TBParametrosPAR_TIPOAMBIENTENFCE.Value),1,1),2);
end;

//###### MONTAGEM #######

function TNfceEmissorFlexDocs.MontarIdentificacao(const U: NFe_Util_2G_Interface): WideString;
var
  dhCont, xJust: String;
  tpEmis: Integer;
begin
  tpEmis:=StrToIntDef(Copy(FDM.TBNfceNFC_TIPOEMISSAO.Value,1,1),1);
  dhCont:='';
  xJust:='';
  if FOffline or (tpEmis=9) then
  begin
    tpEmis:=9;
    if FEntrada=0 then FEntrada:=Now;
    dhCont:=UTC(FEntrada,FEntrada,FDM.TBParametrosPAR_FUSOHORARIO.Value);
    xJust:=FJustificativa;
    if Trim(xJust)='' then xJust:=FDM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value;
  end;

  Result:=U.identificadorRTC(
    FDM.TBEmpresaEMP_ESTADOCODIGO.Value,
    StrToInt(FDM.TBNfceNFC_CODIGONUMERICO.Value),
    FDM.TBNfceNAT_DESCRICAO.Value,
    65,
    FDM.TBNfceNFC_SERIE.Value,
    FDM.TBNfceNFC_CODIGO.Value,
    UTC(FDM.TBNfceNFC_DTEMISSAO.Value,Time,FDM.TBParametrosPAR_FUSOHORARIO.Value),
    '', //a NFC-e nao tem data de saida.
    1, //saida.
    1, //operacao interna.
    IntToStr(FDM.TBEmpresaEMP_CIDADECODIGO.Value),
    '', //sem notas referenciadas.
    4, //4 = DANFCE.
    tpEmis,
    StrToInt(Copy(FDM.TBNfceNFC_CHAVEACESSO.Value,44,1)),
    Ambiente,
    1, //finalidade normal.
    1, //consumidor final.
    StrToIntDef(Copy(FDM.TBNfceNFC_TIPOATENDIMENTO.Value,1,1),1), //1 = presencial.
    0, //aplicativo do contribuinte.
    VersaoProcesso,
    dhCont,
    xJust,
    0, //sem intermediador.
    '',
    '',
    '',
    '',
    ''
  );
end;

function TNfceEmissorFlexDocs.MontarEmitente(const U: NFe_Util_2G_Interface): WideString;
var IM: String;
begin
  FDM.TBAliquotas.Close;
  FDM.TBAliquotas.ParamByName('codigo').AsString:=FDM.TBEmpresaEMP_ESTADO.Value;
  FDM.TBAliquotas.Open;
  IM:='';
  if (FDM.TBEmpresaEMP_IMINFORMAR.Value='EM AMBAS') or (FDM.TBEmpresaEMP_IMINFORMAR.Value='NA NFE') then
  IM:=SoDigitos(FDM.TBEmpresaEMP_IM.Value);
  Result:=U.Emitente2G(
    SoDigitos(FDM.TBEmpresaEMP_CNPJ.Value),
    '',
    FDM.TBEmpresaEMP_NOME.Value,
    FDM.TBEmpresaEMP_NOMEFANTASIA.Value,
    FDM.TBEmpresaEMP_ENDERECO.Value,
    FDM.TBEmpresaEMP_NUMERO.Value,
    '',
    FDM.TBEmpresaEMP_BAIRRO.Value,
    IntToStr(FDM.TBEmpresaEMP_CIDADECODIGO.Value),
    FDM.TBEmpresaEMP_CIDADE.Value,
    FDM.TBEmpresaEMP_ESTADO.Value,
    SoDigitos(FDM.TBEmpresaEMP_CEP.Value),
    IntToStr(FDM.TBEmpresaEMP_PAISCODIGO.Value),
    FDM.TBEmpresaEMP_PAIS.Value,
    SoDigitos(FDM.TBEmpresaEMP_FONE1.Value),
    SoDigitos(FDM.TBEmpresaEMP_IE.Value),
    '', //IE ST: nao se aplica a NFC-e (operacao interna).
    IM,
    SoDigitos(FDM.TBEmpresaEMP_CNAE.Value),
    Copy(FDM.TBEmpresaEMP_ENQUADRAMENTO.Value,1,1)
  );
  FDM.TBAliquotas.Close;
end;

function TNfceEmissorFlexDocs.MontarDestinatario(const U: NFe_Util_2G_Interface): WideString;
//AlimentarNFCeRTC do Firenet: consumidor identificado pelo CPF/CNPJ; o endereco so quando o cliente nao e o consumidor final (1).
var CNPJ, CPF, xNome, Numero: String;
begin
  Result:='';
  CNPJ:=SoDigitos(FDM.TBNfceNFC_CNPJ.Value);
  CPF:='';
  if CNPJ='' then CPF:=SoDigitos(FDM.TBNfceNFC_CPF.Value);
  if (CNPJ='') and (CPF='') then Exit; //consumidor nao identificado: sem destinatario.

  if Ambiente=2 then
  xNome:='NF-E EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL' else
  xNome:=FDM.TBNfceNFC_NOME.Value;

  if FDM.TBNfceNFC_CLIENTE.Value=1 then
  Result:=U.destinatario310(CNPJ, CPF, '', xNome, '', '', '', '', '', '', '', '', '', '', '', '9', '', '', '', '') else
  begin
    Numero:=FDM.TBNfceNFC_NUMERO.Value;
    if Numero='' then Numero:='0';
    Result:=U.destinatario310(
      CNPJ, CPF, '', xNome, FDM.TBNfceNFC_ENDERECO.Value, Numero, FDM.TBNfceNFC_COMPLEMENTO.Value,
      FDM.TBNfceNFC_BAIRRO.Value, IntToStr(FDM.TBNfceNFC_CIDADECODIGO.Value), FDM.TBNfceNFC_CIDADE.Value,
      FDM.TBNfceNFC_ESTADO.Value, SoDigitos(FDM.TBNfceNFC_CEP.Value), '1058', 'BRASIL', SoDigitos(FDM.TBNfceNFC_FONE1.Value),
      '9', '', '', '', ''
    );
  end;
end;

function TNfceEmissorFlexDocs.MontarItem(const U: NFe_Util_2G_Interface): WideString;
var cEAN, vUnCom: String;
begin
  cEAN:='SEM GTIN';
  if FDM.TBNfceItensNCI_CODIGOBARRAS.Value<>'' then cEAN:=FDM.TBNfceItensNCI_CODIGOBARRAS.Value;
  vUnCom:=ValorComPonto(FDM.TBNfceItensNCI_VALORUNIT.AsExtended,8);
  Result:=U.produtoRTC(
    IntToStr(FDM.TBNfceItensNCI_PRODUTO.Value),
    cEAN,
    FDM.TBNfceItensNCI_DESCRICAO.Value,
    FDM.TBNfceItensNCI_CLASSFISCAL.Value,
    '', //nve
    FDM.TBNfceItensNCI_CEST.Value,
    '',
    '',
    FDM.TBNfceItensNCI_BENEFICIO.Value,
    '',
    FDM.TBNfceItensNCI_CFOP.Value,
    FDM.TBNfceItensNCI_UNIDADE.Value,
    FDM.TBNfceItensNCI_QUANTIDADE.AsString,
    vUnCom,
    FDM.TBNfceItensNCI_VALORTOTALBRUTO.AsExtended,
    cEAN, //eantrib
    FDM.TBNfceItensNCI_UNIDADE.Value,
    FDM.TBNfceItensNCI_QUANTIDADE.AsString,
    vUnCom,
    FDM.TBNfceItensNCI_VALORFRETE.AsExtended,
    0, //seguro
    FDM.TBNfceItensNCI_DESCVALOR.AsExtended,
    FDM.TBNfceItensNCI_VALORACESSORIAS.AsExtended,
    1, //compoe o total.
    '', //DI
    '', //exportacao
    '',
    '', //pedido do cliente
    '',
    '', //FCI
    '', //rastro
    '', //credito presumido
    0
  );
end;

function TNfceEmissorFlexDocs.MontarItemICMS(const U: NFe_Util_2G_Interface): WideString;
var CSTIcms: String;
  BCFCP, BCFCPST: Currency;
begin
  CSTIcms:=Zeros(FDM.TBNfceItensNCI_CSTICMS.Value.ToString,2);
  BCFCP:=FDM.TBNfceItensNCI_BASEICMS.AsExtended;
  if FDM.TBNfceItensNCI_ALIQFCP.AsExtended=0 then BCFCP:=0;
  BCFCPST:=FDM.TBNfceItensNCI_BASEICMSST.AsExtended;
  if FDM.TBNfceItensNCI_ALIQFCPST.AsExtended=0 then BCFCPST:=0;

  if (FDM.TBNfceItensNCI_CSTICMS.Value=60) or (FDM.TBNfceItensNCI_CSTICMS.Value=500) then
  Result:=U.icmsEfetNT201805(FDM.TBNfceItensNCI_ORIGEM.Value, CSTIcms, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) else
  Result:=U.icmsNT2020005(
    FDM.TBNfceItensNCI_ORIGEM.Value, CSTIcms, StrToIntDef(Copy(FDM.TBNfceItensNCI_MODICMS.Value,1,1),3),
    FDM.TBNfceItensNCI_ALIQICMSRED.AsExtended, FDM.TBNfceItensNCI_BASEICMS.AsExtended, FDM.TBNfceItensNCI_ALIQICMS.AsExtended,
    FDM.TBNfceItensNCI_VALORICMS.AsExtended, StrToIntDef(Copy(FDM.TBNfceItensNCI_MODICMSST.Value,1,1),6),
    FDM.TBNfceItensNCI_ALIQICMSADICST.AsExtended, FDM.TBNfceItensNCI_ALIQICMSRED.AsExtended,
    FDM.TBNfceItensNCI_BASEICMSST.AsExtended, FDM.TBNfceItensNCI_ALIQICMSST.AsExtended, FDM.TBNfceItensNCI_VALORICMSST.AsExtended,
    0, 0, 0, 0,
    0, 0, FDM.TBNfceNFC_ESTADO.Value,
    FDM.TBNfceNFC_ALIQICMSCREDSN.AsExtended, FDM.TBNfceItensNCI_VALORICMSCREDSN.AsExtended,
    0, 0, 0, 0, BCFCP, FDM.TBNfceItensNCI_ALIQFCP.AsExtended,
    FDM.TBNfceItensNCI_VALORFCP.AsExtended, BCFCPST, FDM.TBNfceItensNCI_ALIQFCPST.AsExtended,
    FDM.TBNfceItensNCI_VALORFCPST.AsExtended, 0, 0, 0, 0, FDM.TBNfceItensNCI_ALIQFCP.AsExtended,
    FDM.TBNfceItensNCI_VALORFCP.AsExtended, FDM.TBNfceItensNCI_VALORFCP.AsExtended,
    0, 0
  );
end;

function TNfceEmissorFlexDocs.MontarItemPIS(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.PIS(Zeros(FDM.TBNfceItensNCI_CSTPIS.AsString,2), FDM.TBNfceItensNCI_BASEPIS.AsExtended, FDM.TBNfceItensNCI_ALIQPIS.AsExtended,
                FDM.TBNfceItensNCI_VALORPIS.AsExtended,0,0);
end;

function TNfceEmissorFlexDocs.MontarItemPISST(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if FDM.TBNfceItensNCI_ALIQPISST.AsExtended>0 then
  Result:=U.PISSTNT2020005(FDM.TBNfceItensNCI_BASEPISST.AsExtended,FDM.TBNfceItensNCI_ALIQPISST.AsExtended,
                           FDM.TBNfceItensNCI_VALORPISST.AsExtended,0,0,SomaST(FDM.TBNfceItensNCI_SOMAPISST.Value));
end;

function TNfceEmissorFlexDocs.MontarItemCOFINS(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:=U.COFINS(Zeros(FDM.TBNfceItensNCI_CSTCOFINS.AsString,2), FDM.TBNfceItensNCI_BASECOFINS.AsExtended,
                   FDM.TBNfceItensNCI_ALIQCOFINS.AsExtended, FDM.TBNfceItensNCI_VALORCOFINS.AsExtended,0,0);
end;

function TNfceEmissorFlexDocs.MontarItemCOFINSST(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if FDM.TBNfceItensNCI_ALIQCOFINSST.AsExtended>0 then
  Result:=U.COFINSSTNT2020005(FDM.TBNfceItensNCI_BASECOFINSST.AsExtended,FDM.TBNfceItensNCI_ALIQCOFINSST.AsExtended,
                              FDM.TBNfceItensNCI_VALORCOFINSST.AsExtended,0,0,SomaST(FDM.TBNfceItensNCI_SOMACOFINSST.Value));
end;

function TNfceEmissorFlexDocs.MontarItemIS(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if FDM.TBNfceItensNCI_VALORIS.AsExtended > 0 then
  Result:=U.IS_(
    FDM.TBNfceItensNCI_CSTIS.Value,
    FDM.TBNfceItensNCI_CLASSTRIBIS.Value,
    FDM.TBNfceItensNCI_BASEIS.AsExtended,
    FDM.TBNfceItensNCI_ALIQIS.AsExtended,
    FDM.TBNfceItensNCI_ALIQISESP.AsExtended,
    FDM.TBNfceItensNCI_UNIDADE.Value,
    FDM.TBNfceItensNCI_QUANTIDADE.AsExtended,
    FDM.TBNfceItensNCI_VALORIS.AsExtended
  );
end;

function TNfceEmissorFlexDocs.MontarItemIBSCBS(const U: NFe_Util_2G_Interface): WideString;
//MontarItemIBSCBS do NfeEmissao com os campos da NFC-e.
var gCBS, gIBSUF, gIBSMun, gTribRegular, gTribCompraGov, gTributo: WideString;
  ValorIBS: Extended;
begin
  FDM.TBClassTrib.Close;
  FDM.TBClassTrib.ParamByName('codigo').AsString:=FDM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value;
  FDM.TBClassTrib.Open;

  gIBSUF:=U.gIBSUF(FDM.TBNfceItensNCI_ALIQIBSUF.AsExtended, FDM.TBNfceItensNCI_ALIQIBSUFDIF.AsExtended,
    FDM.TBNfceItensNCI_VALORIBSUFDIF.AsExtended, FDM.TBNfceItensNCI_VALORIBSUFDEV.AsExtended,
    FDM.TBNfceItensNCI_ALIQIBSUFRED.AsExtended, FDM.TBNfceItensNCI_ALIQIBSUFEFE.AsExtended, FDM.TBNfceItensNCI_VALORIBSUF.AsExtended);
  gIBSMun:=U.gIBSMun(FDM.TBNfceItensNCI_ALIQIBSMUN.AsExtended, FDM.TBNfceItensNCI_ALIQIBSMUNDIF.AsExtended,
    FDM.TBNfceItensNCI_VALORIBSMUNDIF.AsExtended, FDM.TBNfceItensNCI_VALORIBSMUNDEV.AsExtended,
    FDM.TBNfceItensNCI_ALIQIBSMUNRED.AsExtended, FDM.TBNfceItensNCI_ALIQIBSMUNEFE.AsExtended, FDM.TBNfceItensNCI_VALORIBSMUN.AsExtended);
  gCBS:=U.gCBS(FDM.TBNfceItensNCI_ALIQCBS.AsExtended, FDM.TBNfceItensNCI_ALIQCBSDIF.AsExtended,
    FDM.TBNfceItensNCI_VALORCBSDIF.AsExtended, FDM.TBNfceItensNCI_VALORCBSDEV.AsExtended,
    FDM.TBNfceItensNCI_ALIQCBSRED.AsExtended, FDM.TBNfceItensNCI_ALIQCBSEFE.AsExtended, FDM.TBNfceItensNCI_VALORCBS.AsExtended);
  if FDM.TBClassTribCLT_TIPOALIQUOTA.Value='3 - SEM ALIQUOTA' then
  begin
    gIBSUF:=U.gIBSUF(0,0,0,0,0,0,0);
    gIBSMun:=U.gIBSMun(0,0,0,0,0,0,0);
    gCBS:=U.gCBS(0,0,0,0,0,0,0);
  end;

  gTribRegular:='';
  if FDM.TBClassTribCLT_TRIBUTACAOREGULAR.Value='S' then
  gTribRegular:=U.gTribRegular(
    Copy(FDM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value,1,3),
    FDM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value,
    Decimais(FDM.TBNfceItensNCI_ALIQIBSUF.AsExtended * (1-FDM.TBNfceItensNCI_ALIQIBSUFRED.AsExtended/100),2),
    FDM.TBNfceItensNCI_VALORIBSUF.AsExtended,
    Decimais(FDM.TBNfceItensNCI_ALIQIBSMUN.AsExtended * (1-FDM.TBNfceItensNCI_ALIQIBSMUNRED.AsExtended/100),2),
    FDM.TBNfceItensNCI_VALORIBSMUN.AsExtended,
    Decimais(FDM.TBNfceItensNCI_ALIQCBS.AsExtended * (1-FDM.TBNfceItensNCI_ALIQCBSRED.AsExtended/100),2),
    FDM.TBNfceItensNCI_VALORCBS.AsExtended
  );

  gTribCompraGov:='';
  if FDM.TBNfceNFC_GOVERNAMENTAL.Value<>'0 - NENHUM' then
  gTribCompraGov:=U.gCompraGov(
    StrToInt(Copy(FDM.TBNfceNFC_GOVERNAMENTAL.Value,1,1)),
    FDM.TBNfceNFC_GOVERNAMENTALALIQRED.AsExtended,
    StrToInt(Copy(FDM.TBNfceNFC_GOVERNAMENTALOP.Value,1,1))
  );

  if FDM.TBClassTribCLT_TIPOALIQUOTA.Value='3 - SEM ALIQUOTA' then
  ValorIBS:=0 else
  ValorIBS:=FDM.TBNfceItensNCI_VALORIBS.AsExtended;

  gTributo:=U.gIBSCBS(FDM.TBNfceItensNCI_BASEIBSCBS.AsExtended, gIBSUF, gIBSMun, ValorIBS, gCBS, gTribRegular, '', '', gTribCompraGov);
  Result:=U.IBSCBS(FDM.TBNfceItensNCI_CSTIBSCBS.Value, FDM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value, gTributo, '');
end;

function TNfceEmissorFlexDocs.MontarProdutos(const U: NFe_Util_2G_Interface): WideString;
var
  Item: Integer;
  Prefixo: String;
  ICMS, PIS, PISST, COFINS, COFINSST, IS_, IBSCBS, Imposto, Produto: WideString;
begin
  Result:='';
  AbrirItensNfce(FDM);
  FDM.TBNfceItens.First;
  Item:=0;
  while not FDM.TBNfceItens.Eof do
  begin
    Inc(Item);
    Prefixo:='item '+Item.ToString+' ('+FDM.TBNfceItensNCI_DESCRICAO.Value+'): ';
    FEtapa:=Prefixo+'ICMS (icmsNT2020005/icmsEfetNT201805)';
    ICMS:=MontarItemICMS(U);
    FEtapa:=Prefixo+'PIS';
    PIS:=MontarItemPIS(U);
    PISST:=MontarItemPISST(U);
    FEtapa:=Prefixo+'COFINS';
    COFINS:=MontarItemCOFINS(U);
    COFINSST:=MontarItemCOFINSST(U);
    FEtapa:=Prefixo+'IS (IS_)';
    IS_:=MontarItemIS(U);
    FEtapa:=Prefixo+'IBS/CBS (IBSCBS)';
    IBSCBS:=MontarItemIBSCBS(U);
    //a NFC-e nao tem IPI, II, ISS nem ICMS da UF de destino (operacao interna).
    FEtapa:=Prefixo+'impostos (impostoRTC)';
    Imposto:=U.impostoRTC(FDM.TBNfceItensNCI_VALORTRIBUTOS.AsExtended, ICMS, '', '', PIS, PISST, COFINS, COFINSST, '', '', IS_, IBSCBS);
    FEtapa:=Prefixo+'produto (produtoRTC)';
    Produto:=MontarItem(U);
    FEtapa:=Prefixo+'detalhe (detalheRTC)';
    Result:=Result+U.detalheRTC(Item, Produto, Imposto, '', 0, 0, '', '', FDM.TBNfceItensNCI_VALORTOTAL.AsExtended, '');
    FDM.TBNfceItens.Next;
  end;
end;

function TNfceEmissorFlexDocs.MontarTotais(const U: NFe_Util_2G_Interface): WideString;
//MontarTotais do NfeEmissao; o vProd da NFC-e e o NFC_TOTALPRODUTOS (soma de quantidade x unitario, sem o desconto), como no ACBr.
var ICMSTot, IBSCBSTot, gIBS, gCBS, gMono: WideString;
begin
  ICMSTot:=U.totalICMSNT2023001(
    FDM.TBNfceNFC_BASEICMS.AsExtended, FDM.TBNfceNFC_TOTALICMS.AsExtended,
    FDM.TBNfceNFC_BASEICMSST.AsExtended, FDM.TBNfceNFC_TOTALICMSST.AsExtended,
    FDM.TBNfceNFC_TOTALPRODUTOS.AsExtended,
    FDM.TBNfceNFC_VALORFRETE.AsExtended, 0,
    FDM.TBNfceNFC_DESCVALOR.AsExtended, 0,
    0, FDM.TBNfceNFC_TOTALPIS.AsExtended, FDM.TBNfceNFC_TOTALCOFINS.AsExtended,
    FDM.TBNfceNFC_ACREVALOR.AsExtended, FDM.TBNfceNFC_VALORTOTAL.AsExtended,
    FDM.TBNfceNFC_TOTALTRIBUTOS.AsExtended, 0, FDM.TBNfceNFC_TOTALICMSUFDEST.AsExtended,
    FDM.TBNfceNFC_TOTALICMSUFREMET.AsExtended, 0, FDM.TBNfceNFC_TOTALFCP.AsExtended,
    FDM.TBNfceNFC_TOTALFCPST.AsExtended, 0, 0, 0, 0, 0, 0, 0, 0
  );
  gIBS:=U.gIBSTot(FDM.TBNfceNFC_IBSUFDIFERIMENTO.AsExtended, FDM.TBNfceNFC_IBSUFDEVOLUCAO.AsExtended, FDM.TBNfceNFC_IBSUFVALOR.AsExtended,
    FDM.TBNfceNFC_IBSMUNDIFERIMENTO.AsExtended, FDM.TBNfceNFC_IBSMUNDEVOLUCAO.AsExtended, FDM.TBNfceNFC_IBSMUNVALOR.AsExtended,
    FDM.TBNfceNFC_IBSVALOR.AsExtended, FDM.TBNfceNFC_IBSCREDPRES.AsExtended, FDM.TBNfceNFC_IBSCREDPRESSUS.AsExtended);
  gCBS:=U.gCBSTot(FDM.TBNfceNFC_CBSDIFERIMENTO.AsExtended, FDM.TBNfceNFC_CBSDEVOLUCAO.AsExtended, FDM.TBNfceNFC_CBSVALOR.AsExtended,
    FDM.TBNfceNFC_CBSCREDPRES.AsExtended, FDM.TBNfceNFC_CBSCREDPRESSUS.AsExtended);
  gMono:=U.gMonoTot(FDM.TBNfceNFC_IBSMONO.AsExtended, FDM.TBNfceNFC_CBSMONO.AsExtended, FDM.TBNfceNFC_IBSMONORETENCAO.AsExtended,
    FDM.TBNfceNFC_CBSMONORETENCAO.AsExtended, FDM.TBNfceNFC_IBSMONORETIDO.AsExtended, FDM.TBNfceNFC_CBSMONORETIDO.AsExtended);

  //como na NF-e, vale a classificacao tributaria do ultimo item (TBClassTrib aberta pelo MontarItemIBSCBS).
  if FDM.TBClassTribCLT_TIPOALIQUOTA.Value<>'3 - SEM ALIQUOTA' then
  IBSCBSTot:=U.IBSCBSTot(FDM.TBNfceNFC_BASEIBSCBS.AsExtended, gIBS, gCBS, gMono) else
  IBSCBSTot:=U.IBSCBSTot(FDM.TBNfceNFC_BASEIBSCBS.AsExtended, '', '', '');

  Result:=U.totalRTC(ICMSTot, '', '', FDM.TBNfceNFC_TOTALIS.AsExtended, IBSCBSTot, FDM.TBNfceNFC_VALORTOTALRTC.AsExtended);
end;

function TNfceEmissorFlexDocs.MontarPagamento(const U: NFe_Util_2G_Interface): WideString;
//Pag do AlimentarNFCeRTC: uma detPag por forma usada e o troco.
var Detalhes: WideString;
  TipoIntegracao: String;
begin
  Detalhes:='';
  AbrirPagamentosNfce(FDM);
  FDM.TBNfcePagamentos.First;
  while not FDM.TBNfcePagamentos.Eof do
  begin
    if FDM.TBNfcePagamentosNCP_VALOR.AsExtended>0 then
    begin
      TipoIntegracao:='';
      if (FDM.TBNfcePagamentosCPG_TIPOINTEGRACAO.Value<>'') and (FDM.TBNfcePagamentosCPG_TIPOINTEGRACAO.Value<>'0 - NAO INFORMAR') then
      TipoIntegracao:=Copy(FDM.TBNfcePagamentosCPG_TIPOINTEGRACAO.Value,1,1);
      Detalhes:=Detalhes+U.detPag('', Copy(FDM.TBNfcePagamentosCPG_MEIOPAGAMENTO.Value,1,2), FDM.TBNfcePagamentosNCP_VALOR.AsExtended,
                                  TipoIntegracao, '', '', '');
    end;
    FDM.TBNfcePagamentos.Next;
  end;
  FDM.TBNfcePagamentos.Close;
  if Detalhes='' then
  raise Exception.Create('A NFC-e não tem formas de pagamento.');
  Result:=U.pagamento400(Detalhes,FDM.TBNfceNFC_VALORTROCO.AsExtended);
end;

function TNfceEmissorFlexDocs.MontarInfoAdicional(const U: NFe_Util_2G_Interface): WideString;
var Fisco, Complementar: String;
begin
  Result:='';
  Fisco:=DeleteLineBreaks(FDM.TBNfceNFC_INFOADICFISCO.Value);
  Complementar:=DeleteLineBreaks(FDM.TBNfceNFC_OBSERVACOES.Value);
  if (Fisco<>'') or (Complementar<>'') then
  Result:=U.infAdic2G(Fisco,Complementar,'','','');
end;

function TNfceEmissorFlexDocs.MontarAutXML(const U: NFe_Util_2G_Interface): WideString;
begin
  Result:='';
  if SoDigitos(FDM.TBEmpresaFOR_CNPJ.Value)<>'' then
  Result:=U.autXML(SoDigitos(FDM.TBEmpresaFOR_CNPJ.Value),'');
end;

function TNfceEmissorFlexDocs.MontarRespTecnico(const U: NFe_Util_2G_Interface): WideString;
begin
  if FDM.TBParametrosPAR_CSRT.Value<>'' then
  Result:=U.infRespTec(RespTecCNPJ,RespTecContato,RespTecEmail,RespTecFone,FDM.TBParametrosPAR_CSRTID.Value.ToString,
                       FDM.TBParametrosPAR_CSRT.Value,FDM.TBNfceNFC_CHAVEACESSO.Value) else
  Result:=U.infRespTec(RespTecCNPJ,RespTecContato,RespTecEmail,RespTecFone,'','','');
end;

function TNfceEmissorFlexDocs.MontarXML: WideString;
//cada parte numa etapa (FEtapa), para o erro da NFe_Util dizer onde aconteceu.
var
  U: NFe_Util_2G_Interface;
  Ide, Emit, Dest, Det, Total, Transp, Pag, InfAdic, AutXML, RespTec: WideString;
begin
  FDM.AbrirEmpresaParametros;
  U:=CoUtil.Create;
  try
    FEtapa:='identificação (identificadorRTC)';
    Ide:=MontarIdentificacao(U);
    FEtapa:='emitente (Emitente2G)';
    Emit:=MontarEmitente(U);
    FEtapa:='destinatário (destinatario310)';
    Dest:=MontarDestinatario(U);
    Det:=MontarProdutos(U); //a etapa e marcada item a item.
    FEtapa:='totais (totalRTC)';
    Total:=MontarTotais(U);
    FEtapa:='transporte (transportador2G)';
    Transp:=U.transportador2G('9','','','','','','',''); //a NFC-e nao tem frete.
    FEtapa:='pagamento (detPag/pagamento400)';
    Pag:=MontarPagamento(U);
    FEtapa:='informações adicionais (infAdic2G)';
    InfAdic:=MontarInfoAdicional(U);
    FEtapa:='autorização do XML (autXML)';
    AutXML:=MontarAutXML(U);
    FEtapa:='responsável técnico (infRespTec)';
    RespTec:=MontarRespTecnico(U);
    FEtapa:='montagem do XML (NFe2024003)';
    Result:=U.NFe2024003(
      FDM.TBParametrosPAR_VERSAOXML.Value,
      FDM.TBNfceNFC_CHAVEACESSO.Value,
      Ide, Emit, '', Dest, '', '',
      Det, Total, Transp,
      '', //sem cobranca.
      Pag, InfAdic, '', '', '', AutXML, RespTec, '', ''
    );
  finally
    U:=nil;
  end;
  Result:=RemoveAcentosXML(Result);
end;

function TNfceEmissorFlexDocs.Assinar(const XML: WideString; out QRCode: String): WideString;
//AssinarNFCe400: assina e monta o infNFeSupl (QR Code versao 2 com o CSC do ambiente).
var
  U: NFe_Util_2G_Interface;
  cStat: Integer;
  Msg, Lote, UrlNFCe: WideString;
  IdCSC, CSC, URLQRCode, URLConsulta: String;
begin
  FEtapa:='assinatura e QR Code (AssinarNFCe400)';
  UrlsNfce(FDM.TBEmpresaEMP_ESTADO.Value,Ambiente=1,URLQRCode,URLConsulta);
  if Ambiente=1 then
  begin
    IdCSC:=FDM.TBParametrosPAR_NFCECSCID.AsString;
    CSC:=FDM.TBParametrosPAR_NFCECSC.Value;
    if LerIni('URLQRCODE')<>'' then URLQRCode:=LerIni('URLQRCODE');
    if LerIni('URLCONSULTA')<>'' then URLConsulta:=LerIni('URLCONSULTA');
  end else
  begin
    IdCSC:=FDM.TBParametrosPAR_NFCECSCIDHOMOLOGACAO.AsString;
    CSC:=FDM.TBParametrosPAR_NFCECSCHOMOLOGACAO.Value;
    if LerIni('URLQRCODEHOM')<>'' then URLQRCode:=LerIni('URLQRCODEHOM');
    if LerIni('URLCONSULTAHOM')<>'' then URLConsulta:=LerIni('URLCONSULTAHOM');
  end;
  if (Trim(IdCSC)='') or (Trim(CSC)='') then
  raise Exception.Create('Informe o CSC e o identificador do CSC da NFC-e nos parâmetros.');
  if (URLQRCode='') or (URLConsulta='') then
  raise Exception.Create('Sem as URLs do QR Code e da consulta da NFC-e para a UF '+FDM.TBEmpresaEMP_ESTADO.Value+
                         '. Informe-as no Parametros.ini do Phill, seção [NFCE].');

  cStat:=0;
  Msg:='';
  Lote:='';
  UrlNFCe:='';
  U:=CoUtil.Create;
  try
    Result:=U.AssinarNFCe400(XML, NomeCertificadoFlexDocs(FDM), IdCSC, CSC, '2', URLQRCode, URLConsulta, '1', cStat, Msg, Lote, UrlNFCe);
  finally
    U:=nil;
  end;
  if Trim(Result)='' then
  raise Exception.Create('Não foi possível assinar a NFC-e ('+cStat.ToString+'): '+String(Msg));
  QRCode:=UrlNFCe;
  if QRCode='' then QRCode:=TagXML(Result,'qrCode').Replace('<![CDATA[','').Replace(']]>','');
end;

function TNfceEmissorFlexDocs.EnviarAssinado(const XMLAssinado: WideString; const Arquivo: String): TNfceRetorno;
//EnviaNFSincrono com o XML ja assinado (com o QR Code). Autorizada: grava o -procNFCe.xml.
var
  U: NFe_Util_2G_Interface;
  cStat: Integer;
  ProcNFe, MsgDados, RetWS, Msg, Protocolo, ProtocoloDH, NFAssinada: WideString;
begin
  Result.Limpar;
  cStat:=0;
  MsgDados:='';
  RetWS:='';
  Msg:='';
  Protocolo:='';
  ProtocoloDH:='';
  NFAssinada:='';
  FEtapa:='envio (EnviaNFSincrono)';
  U:=CoUtil.Create;
  try
    ProcNFe:=U.EnviaNFSincrono(FDM.TBParametrosPAR_SIGLAWS.Value, XMLAssinado, NomeCertificadoFlexDocs(FDM),
      FDM.TBParametrosPAR_VERSAOXML.Value, MsgDados, RetWS, cStat, Msg, Protocolo, ProtocoloDH, NFAssinada, ProxyNFe(FDM),
      FDM.TBParametrosPAR_PROXYUSER.Value, FDM.TBParametrosPAR_PROXYPASSWORD.Value, FDM.TBParametrosPAR_LICENCADLL.Value);
  finally
    U:=nil;
  end;
  Result.CStat:=cStat;
  Result.XMotivo:=Msg;
  if ProcNFe<>'' then
  begin
    Result.Autorizada:=True;
    Result.Protocolo:=Protocolo;
    Result.DhRecbto:=ProtocoloDH;
    SalvarArquivo(Arquivo+'-procNFCe.xml',ProcNFe);
  end else
  if Trim(RetWS)='' then
  Result.ErroComunicacao:=True; //montado e assinado, e a SEFAZ nao respondeu.
  Result.Log:='cStat: '+cStat.ToString+#13#10+'Motivo: '+String(Msg)+#13#10+'Protocolo: '+String(Protocolo)+#13#10+
              'Data/hora: '+String(ProtocoloDH);
  if Trim(RetWS)<>'' then Result.Log:=Result.Log+#13#10+'Retorno: '+String(RetWS);
end;

//###### OPERACOES #######

function TNfceEmissorFlexDocs.Enviar: TNfceRetorno;
var
  XML: WideString;
  QRCode, Arquivo: String;
begin
  FOffline:=False;
  FEtapa:='início';
  Arquivo:=Pasta(FDM.TBNfceNFC_DTEMISSAO.Value)+FDM.TBNfceNFC_CHAVEACESSO.Value;
  IniciarCOM;
  try
    try
      XML:=Assinar(MontarXML,QRCode);
      SalvarArquivo(Arquivo+'-NFCe.xml',XML);
      Result:=EnviarAssinado(XML,Arquivo);
    except on ex:Exception do
      raise Exception.Create('NFC-e (FlexDocs), etapa '+FEtapa+': '+ex.Message);
    end;
  finally
    FinalizarCOM;
  end;
  Result.QRCode:=QRCode;
end;

function TNfceEmissorFlexDocs.GerarOffline(const Justificativa: String; Entrada: TDateTime): TNfceRetorno;
var
  XML: WideString;
  QRCode: String;
begin
  Result.Limpar;
  FOffline:=True;
  FJustificativa:=Justificativa;
  FEntrada:=Entrada;
  FEtapa:='início';
  IniciarCOM;
  try
    try
      XML:=Assinar(MontarXML,QRCode);
    except on ex:Exception do
      raise Exception.Create('NFC-e off-line (FlexDocs), etapa '+FEtapa+': '+ex.Message);
    end;
  finally
    FinalizarCOM;
  end;
  SalvarArquivo(Pasta(FDM.TBNfceNFC_DTEMISSAO.Value)+FDM.TBNfceNFC_CHAVEACESSO.Value+'-NFCe.xml',XML);
  Result.QRCode:=QRCode;
  Result.XMotivo:='NFC-e emitida em contingência off-line.';
  Result.Log:='Emitida em contingência off-line (tpEmis 9).'+#13#10+'Entrada em contingência: '+DateTimeToStr(Entrada)+#13#10+
              'Justificativa: '+Justificativa;
end;

function TNfceEmissorFlexDocs.TransmitirOffline(Emissao: TDate; const Chave: String): TNfceRetorno;
var Arquivo: String;
begin
  FDM.AbrirEmpresaParametros;
  Arquivo:=Pasta(Emissao)+Chave;
  if not FileExists(Arquivo+'-NFCe.xml') then
  raise Exception.Create('O XML da NFC-e emitida off-line não foi encontrado: '+ExtractFileName(Arquivo)+'-NFCe.xml');
  IniciarCOM;
  try
    try
      Result:=EnviarAssinado(TFile.ReadAllText(Arquivo+'-NFCe.xml',TEncoding.UTF8),Arquivo);
    except on ex:Exception do
      raise Exception.Create('NFC-e (FlexDocs), etapa '+FEtapa+': '+ex.Message);
    end;
  finally
    FinalizarCOM;
  end;
  Result.QRCode:=TagXML(TFile.ReadAllText(Arquivo+'-NFCe.xml',TEncoding.UTF8),'qrCode').Replace('<![CDATA[','').Replace(']]>','');
end;

function TNfceEmissorFlexDocs.Consultar(Emissao: TDate; const Chave: String): TNfceRetorno;
//ConsultaNF2G pela chave; autorizada e com o -NFCe.xml na pasta, monta o -procNFCe.xml (CriaProcNFe2G), se ainda nao existir.
var
  U: NFe_Util_2G_Interface;
  I, Resultado: Integer;
  DadosMsg, RetWS, Msg, NFeAssinada, Protocolo, RetCanc, ProcNFe: WideString;
  Arquivo: String;
begin
  Result.Limpar;
  FDM.AbrirEmpresaParametros;
  Arquivo:=Pasta(Emissao)+Chave;
  DadosMsg:='';
  RetWS:='';
  Msg:='';
  IniciarCOM;
  try
    U:=CoUtil.Create;
    try
      I:=U.ConsultaNF2G(FDM.TBParametrosPAR_SIGLAWS.Value, Ambiente, NomeCertificadoFlexDocs(FDM), FDM.TBParametrosPAR_VERSAOXML.Value,
                        DadosMsg, RetWS, Msg, Chave, ProxyNFe(FDM), FDM.TBParametrosPAR_PROXYUSER.Value,
                        FDM.TBParametrosPAR_PROXYPASSWORD.Value);
      Result.CStat:=StrToIntDef(TagXML(RetWS,'cStat'),0);
      Result.XMotivo:=TagXML(RetWS,'xMotivo');
      if Result.XMotivo='' then Result.XMotivo:=Msg;
      Result.Protocolo:=TagXML(RetWS,'nProt');
      Result.DhRecbto:=TagXML(RetWS,'dhRecbto');
      Result.Autorizada:=(Result.CStat=100) or (Result.CStat=150);
      if (I<=0) and (Trim(RetWS)='') then Result.ErroComunicacao:=True;

      if Result.Autorizada and FileExists(Arquivo+'-NFCe.xml') and not FileExists(Arquivo+'-procNFCe.xml') then
      begin
        NFeAssinada:=TFile.ReadAllText(Arquivo+'-NFCe.xml',TEncoding.UTF8);
        Result.QRCode:=TagXML(NFeAssinada,'qrCode').Replace('<![CDATA[','').Replace(']]>','');
        Protocolo:='';
        RetCanc:='';
        Resultado:=0;
        ProcNFe:=U.CriaProcNFe2G(FDM.TBParametrosPAR_SIGLAWS.Value, NFeAssinada, Protocolo, RetCanc, Resultado,
                                 NomeCertificadoFlexDocs(FDM), Msg, ProxyNFe(FDM), FDM.TBParametrosPAR_PROXYUSER.Value,
                                 FDM.TBParametrosPAR_PROXYPASSWORD.Value);
        if ProcNFe<>'' then SalvarArquivo(Arquivo+'-procNFCe.xml',ProcNFe);
      end;
    finally
      U:=nil;
    end;
  finally
    FinalizarCOM;
  end;
  Result.Log:='Data/Hora: '+Result.DhRecbto+#13#10+'Protocolo: '+Result.Protocolo+#13#10+'Motivo: '+Result.XMotivo+#13#10+
              'cStat: '+Result.CStat.ToString;
end;

function TNfceEmissorFlexDocs.Cancelar(Emissao: TDate; const Chave, Protocolo, Justificativa: String): TNfceRetorno;
//CancelaNFEvento (como o NfeCancelamento do Phill): 135, 136 ou 155 = cancelamento registrado; grava o -procCancNFCe.xml.
var
  U: NFe_Util_2G_Interface;
  cStat: Integer;
  MsgDados, RetWS, Msg, ProtocoloCanc, DHProtocoloCanc, ProcCanc: WideString;
begin
  Result.Limpar;
  FDM.AbrirEmpresaParametros;
  cStat:=0;
  MsgDados:='';
  RetWS:='';
  Msg:='';
  ProtocoloCanc:='';
  DHProtocoloCanc:='';
  IniciarCOM;
  try
    U:=CoUtil.Create;
    try
      ProcCanc:=U.CancelaNFEvento(FDM.TBParametrosPAR_SIGLAWS.Value, Ambiente, NomeCertificadoFlexDocs(FDM), '4.00', MsgDados, RetWS,
        cStat, Msg, Chave, Protocolo, Justificativa, FormatDateTime('yyyy"-"mm"-"dd"  "hh":"nn":"ss',Now), ProtocoloCanc,
        DHProtocoloCanc, ProxyNFe(FDM), FDM.TBParametrosPAR_PROXYUSER.Value, FDM.TBParametrosPAR_PROXYPASSWORD.Value,
        FDM.TBParametrosPAR_LICENCADLL.Value);
    finally
      U:=nil;
    end;
  finally
    FinalizarCOM;
  end;
  Result.CStat:=cStat;
  Result.XMotivo:=Msg;
  Result.Protocolo:=ProtocoloCanc;
  Result.DhRecbto:=DHProtocoloCanc;
  Result.Autorizada:=(cStat=135) or (cStat=136) or (cStat=155);
  if Result.Autorizada and (ProcCanc<>'') then
  SalvarArquivo(Pasta(Emissao)+Chave+'-procCancNFCe.xml',ProcCanc);
  if (cStat=0) and (Trim(RetWS)='') then Result.ErroComunicacao:=True;
  Result.Log:='Protocolo: '+Result.Protocolo+#13#10+'Data/Hora: '+Result.DhRecbto+#13#10+'cStat: '+cStat.ToString+#13#10+'Motivo: '+Result.XMotivo;
end;

function TNfceEmissorFlexDocs.Inutilizar(Emissao: TDate; const ArquivoBase: String; Modelo, Serie, NumeroInicial, NumeroFinal: Integer;
  const Justificativa: String): TNfceRetorno;
//InutilizaNroNF2G (como o NfeCancelamento do Phill): 102 = inutilizada; grava o <ArquivoBase>-procInutNFCe.xml.
var
  U: NFe_Util_2G_Interface;
  cStat: Integer;
  MsgDados, RetWS, Msg, ProtocoloInut, DHProtocoloInut, ProcInut: WideString;
begin
  Result.Limpar;
  FDM.AbrirEmpresaParametros;
  cStat:=0;
  MsgDados:='';
  RetWS:='';
  Msg:='';
  ProtocoloInut:='';
  DHProtocoloInut:='';
  IniciarCOM;
  try
    U:=CoUtil.Create;
    try
      ProcInut:=U.InutilizaNroNF2G(FDM.TBParametrosPAR_SIGLAWS.Value, Ambiente, NomeCertificadoFlexDocs(FDM),
        FDM.TBParametrosPAR_VERSAOXML.Value, MsgDados, RetWS, cStat, Msg, IntToStr(FDM.TBEmpresaEMP_ESTADOCODIGO.Value),
        FormatDateTime('yy',Emissao), SoDigitos(FDM.TBEmpresaEMP_CNPJ.Value), IntToStr(Modelo), IntToStr(Serie),
        IntToStr(NumeroInicial), IntToStr(NumeroFinal), Trim(Justificativa), ProtocoloInut, DHProtocoloInut, ProxyNFe(FDM),
        FDM.TBParametrosPAR_PROXYUSER.Value, FDM.TBParametrosPAR_PROXYPASSWORD.Value, FDM.TBParametrosPAR_LICENCADLL.Value);
    finally
      U:=nil;
    end;
  finally
    FinalizarCOM;
  end;
  Result.CStat:=cStat;
  Result.XMotivo:=Msg;
  Result.Protocolo:=ProtocoloInut;
  Result.DhRecbto:=DHProtocoloInut;
  Result.Autorizada:=cStat=102;
  if Result.Autorizada and (ProcInut<>'') then
  SalvarArquivo(Pasta(Emissao)+ArquivoBase+'-procInutNFCe.xml',ProcInut);
  if (cStat=0) and (Trim(RetWS)='') then Result.ErroComunicacao:=True;
  Result.Log:='cStat: '+cStat.ToString+#13#10+'Motivo: '+Result.XMotivo+#13#10+'Modelo: '+Modelo.ToString+#13#10+'Serie: '+Serie.ToString+
              #13#10+'NumeroInicial: '+NumeroInicial.ToString+#13#10+'NumeroFinal: '+NumeroFinal.ToString+#13#10+
              'Protocolo: '+Result.Protocolo+#13#10+'Data/hora: '+Result.DhRecbto;
end;

function TNfceEmissorFlexDocs.StatusServico: TNfceRetorno;
//ConsultaStatus2G (como o status da NF-e do Phill): 107 = servico em operacao.
var
  U: NFe_Util_2G_Interface;
  DadosMsg, RetWS, Msg: WideString;
begin
  Result.Limpar;
  FDM.AbrirEmpresaParametros;
  DadosMsg:='';
  RetWS:='';
  Msg:='';
  IniciarCOM;
  try
    U:=CoUtil.Create;
    try
      U.ConsultaStatus2G(FDM.TBParametrosPAR_SIGLAWS.Value, FDM.TBParametrosPAR_SIGLAUF.Value, Ambiente, NomeCertificadoFlexDocs(FDM),
        FDM.TBParametrosPAR_VERSAOXML.Value, DadosMsg, RetWS, Msg, ProxyNFe(FDM), FDM.TBParametrosPAR_PROXYUSER.Value,
        FDM.TBParametrosPAR_PROXYPASSWORD.Value);
    finally
      U:=nil;
    end;
  finally
    FinalizarCOM;
  end;
  Result.CStat:=StrToIntDef(TagXML(RetWS,'cStat'),0);
  Result.XMotivo:=TagXML(RetWS,'xMotivo');
  if Result.XMotivo='' then Result.XMotivo:=Msg;
  Result.Autorizada:=Result.CStat=107;
  if Trim(RetWS)='' then Result.ErroComunicacao:=True;
  Result.Log:='cStat: '+Result.CStat.ToString+#13#10+'xMotivo: '+Result.XMotivo+#13#10+'Retorno: '+String(RetWS);
end;

end.
