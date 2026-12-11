//Atualizacoes:
//2026.12.11 - Criada: impressao, relatorio, arquivos e e-mail da NFS-e pelo Angus (rota firenet/nfses), port do FormNfse do Firenet:
//             DANFSE nacional (GerarDANFSENacionalFast, frxReport3 do NfseFast; op danfse), relatorio NFSe no periodo (NfseRel,
//             frxReport2; op rel01), arquivos XML da NFS-e (FormNfseArquivosXML; ops arquivos e xml), ZIP dos XMLs
//             (SalvarZIPXMLsComo1Click; op zip), associar arquivo XML baixado (AssociarArquivoXMLBaixado1Click; op associarxml) e
//             e-mail (EnviarNFSePorEmail1Click/GerarEmail; op email).
unit NfseImpressao;

//##############################################################################
// Os XMLs ficam no Phill, em PASTA_EMPRESAS\<EMP_CODIGO>\nfses\<ano>\<mes>\  //
// (PastaDFe do NfeComum), no lugar do PAR_REPOSITORIONFSE. Nomes do Firenet: //
// <codigo 10>-dps.xml e <chave>-NFSe.xml. Tudo volta para o Angus em base64. //
// Logo da NFS-e nacional (Picture2 do DANFSE): LogoNfseH.png na pasta do     //
// Phill.exe, carregado aqui (no Firenet era pelo script do relatorio).       //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Danfse(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function PDFDanfse(DM: TDMFirenet; NFS_CODIGO: Integer; const Usuario: String): String;
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Arquivos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ArquivoXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ZipNfse(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function AssociarXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Email(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

implementation
uses System.Classes, System.IOUtils, System.Types, System.Zip, System.RegularExpressions, Data.DB, FireDAC.Comp.Client, frxClass,
     Main, Funcoes, NfeComum, NfseFast, Firenet.Nfses;

const
  PrefixLog='NFSE.IMPRESSAO: ';
  TamanhoMaximoXML=5*1024*1024;

function CriarFormNfseFast(DM: TDMFirenet): TFormNfseFast;
//o NfseFast com todas as queries e transacoes na conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra
//empresa).
var i: Integer;
begin
  Result:=TFormNfseFast.Create(nil);
  for i:=0 to Result.ComponentCount-1 do
    if Result.Components[i] is TFDQuery then TFDQuery(Result.Components[i]).Connection:=DM.FDConnection1 else
    if Result.Components[i] is TFDTransaction then TFDTransaction(Result.Components[i]).Connection:=DM.FDConnection1;
end;

function Emp(DM: TDMFirenet; const Campo: String): String;
begin
  Result:=DM.TBEmpresa.FieldByName(Campo).AsString;
end;

function NomeSeguro(const Nome: String): Boolean;
//so o nome do arquivo, sem pasta (evita sair da pasta das NFS-e).
begin
  Result:=(Nome<>'') and (Nome=ExtractFileName(Nome)) and (Pos('..',Nome)=0) and (Pos(':',Nome)=0);
end;

function CodigoArquivo(NFS_CODIGO: Integer): String;
begin
  Result:=Format('%.10d',[NFS_CODIGO]);
end;

//###### DANFSE #######

function PDFDanfse(DM: TDMFirenet; NFS_CODIGO: Integer; const Usuario: String): String;
//GerarDANFSENacionalFast do FormNfse do Firenet (frxReport3 do NfseFast). Devolve o PDF em base64.
var
  Form: TFormNfseFast;
  Logo: TfrxComponent;
  ArquivoLogo, Ambiente: String;
begin
  Form:=nil;
  try
    AbrirNfse(DM,NFS_CODIGO);
    DM.AbrirEmpresaParametros;
    Form:=CriarFormNfseFast(DM);

    Form.QY03.Close;
    Form.QY03.ParamByName('codigo').AsInteger:=NFS_CODIGO;
    Form.QY03.Open;
    Form.QY03a.Open;

    {$REGION 'Alimenta variaveis do relatorio.'}
    Ambiente:=Copy(Trim(DM.TBParametrosPAR_TIPOAMBIENTENFSE.Value),1,1);
    Form.frxReport3.Variables['OVERLAY']:=QuotedStr('');
    if Ambiente='2' then
    Form.frxReport3.Variables['OVERLAY']:=QuotedStr('SEM VALOR FISCAL') else
    begin
      if DM.TBNfseNFS_STATUS.Value='A' then Form.frxReport3.Variables['OVERLAY']:=QuotedStr('SEM VALOR FISCAL') else //impressao de espelho.
      if DM.TBNfseNFS_STATUS.Value='I' then Form.frxReport3.Variables['OVERLAY']:=QuotedStr('SEM VALOR FISCAL') else
      if DM.TBNfseNFS_STATUS.Value='C' then Form.frxReport3.Variables['OVERLAY']:=QuotedStr('CANCELADA');
    end;
    Form.frxReport3.Variables['AMBIENTE']             :=QuotedStr(Ambiente);
    Form.frxReport3.Variables['EMP_BAIRRO']           :=QuotedStr(Emp(DM,'EMP_BAIRRO'));
    Form.frxReport3.Variables['EMP_CEP']              :=QuotedStr(Emp(DM,'EMP_CEP'));
    Form.frxReport3.Variables['EMP_CIDADE']           :=QuotedStr(Emp(DM,'EMP_CIDADE'));
    Form.frxReport3.Variables['EMP_CIDADECODIGO']     :=QuotedStr(Emp(DM,'EMP_CIDADECODIGO'));
    Form.frxReport3.Variables['EMP_CNPJ']             :=QuotedStr(Emp(DM,'EMP_CNPJ'));
    Form.frxReport3.Variables['EMP_EMAIL']            :=QuotedStr(Emp(DM,'EMP_EMAIL'));
    Form.frxReport3.Variables['EMP_ENDERECO']         :=QuotedStr(Emp(DM,'EMP_ENDERECO'));
    Form.frxReport3.Variables['EMP_ENQUADRAMENTO']    :=QuotedStr(Emp(DM,'EMP_ENQUADRAMENTO'));
    Form.frxReport3.Variables['EMP_ESTADO']           :=QuotedStr(Emp(DM,'EMP_ESTADO'));
    Form.frxReport3.Variables['EMP_FONE1']            :=QuotedStr(Emp(DM,'EMP_FONE1'));
    Form.frxReport3.Variables['EMP_HOMEPAGE']         :=QuotedStr(Emp(DM,'EMP_HOMEPAGE'));
    Form.frxReport3.Variables['EMP_IE']               :=QuotedStr(Emp(DM,'EMP_IE'));
    Form.frxReport3.Variables['EMP_IM']               :=QuotedStr(Emp(DM,'EMP_IM'));
    Form.frxReport3.Variables['EMP_NOME']             :=QuotedStr(Emp(DM,'EMP_NOME'));
    Form.frxReport3.Variables['EMP_NUMERO']           :=QuotedStr(Emp(DM,'EMP_NUMERO'));
    Form.frxReport3.Variables['EMP_REGIMEAPURACAOISS']:=QuotedStr(Emp(DM,'EMP_REGIMEAPURACAOISS'));
    Form.frxReport3.Variables['TRIBUTOSAPROX']        :=QuotedStr(
      'Totais aproximados dos Tributos cfe. Lei nº12.741/2012: Federais: '+Format('%m',[DM.TBNfseNFS_TOTALTRIBUTOSFED.AsExtended])+
      '; Estaduais: '+Format('%m',[DM.TBNfseNFS_TOTALTRIBUTOSEST.AsExtended])+'; Municipais: '+Format('%m',[DM.TBNfseNFS_TOTALTRIBUTOSMUN.AsExtended])
    );
    Form.frxReport3.Variables['USUARIO']              :=QuotedStr(Usuario);
    {$ENDREGION}

    //logo da NFS-e nacional (no Firenet o script carregava o LogoNfseH.png da pasta do executavel).
    ArquivoLogo:=ExtractFilePath(ParamStr(0))+'LogoNfseH.png';
    Logo:=Form.frxReport3.FindObject('Picture2');
    if (Logo is TfrxPictureView) and FileExists(ArquivoLogo) then
    TfrxPictureView(Logo).Picture.LoadFromFile(ArquivoLogo);

    Result:=ExportarRelatorioBase64(Form.frxReport3,Form.frxPDFExport1);
  finally
    FreeAndNil(Form);
  end;
end;

function Danfse(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op danfse: NFS_CODIGO. DANFSE (e "Salvar PDF DANFSE como...") do FormNfse: o PDF em base64. Como no Firenet, sai em qualquer status
//(em aberto e inutilizada com "SEM VALOR FISCAL", cancelada com "CANCELADA").
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(danfse) '+NFS_CODIGO.ToString);
    Result:=RetornoOK(TJSONString.Create(PDFDanfse(DM,NFS_CODIGO,ApelidoUsuario(Req))));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(danfse) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### RELATORIO #######

function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op rel01: BitBtn1Click do NfseRel do Firenet (NFSe no periodo). Filtros: DATAINICIAL e DATAFINAL (aaaa-mm-dd), STATUS (TODAS, ABERTAS,
//FINALIZADAS ou CANCELADAS), CLIENTE/CLI_NOME e VENDEDOR/VEN_NOME (os nomes so vao para o cabecalho). Os filtros vao como parametros.
var
  Form: TFormNfseFast;
  Where, Status: String;
  DataInicial, DataFinal: TDateTime;
  Cliente, Vendedor: Integer;

  function Campo(const Nome: String): String;
  begin
    Result:=Copy(Trim(Req.ContentFields.Field(Nome).AsString),1,100);
  end;

begin
  Form:=nil;
  try
    try
      DataInicial:=Req.ContentFields.Field('DATAINICIAL').AsDate;
      DataFinal:=Req.ContentFields.Field('DATAFINAL').AsDate;
      Status:=UpperCase(Campo('STATUS'));
      if Status='' then Status:='TODAS';
      Cliente:=SoNumeros(Campo('CLIENTE'));
      Vendedor:=SoNumeros(Campo('VENDEDOR'));
      FormMain.Logar(PrefixLog+'(rel01) '+Status);

      Where:='';
      if Status='ABERTAS' then Where:=Where+' and NFS_STATUS=''A''' else
      if Status='CANCELADAS' then Where:=Where+' and NFS_STATUS=''C''' else
      if Status='FINALIZADAS' then Where:=Where+' and NFS_STATUS=''F''';
      if Cliente<>0 then Where:=Where+' and NFS_CLIENTE=:cliente';
      if Vendedor<>0 then Where:=Where+' and NFS_VENDEDOR=:vendedor';

      DM.AbrirEmpresaParametros;
      Form:=CriarFormNfseFast(DM);
      Form.QY02.Close;
      Form.QY02.SQL.Text:=
        'select NFS_CLIENTE, NFS_CODIGO, NFS_DTEMISSAO, NFS_NUMERONOTA, NFS_STATUS, '+
        'NFS_TOMNOME, NFS_TOTALISS, NFS_VALORISSRETIDO, NFS_VALORLIQUIDO, NFS_VENDEDOR from NFSE '+
        'where NFS_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
        'order by NFS_DTEMISSAO, NFS_TOMNOME';
      Form.QY02.ParamByName('datainicial').AsDate:=DataInicial;
      Form.QY02.ParamByName('datafinal').AsDate:=DataFinal;
      if Cliente<>0 then Form.QY02.ParamByName('cliente').AsInteger:=Cliente;
      if Vendedor<>0 then Form.QY02.ParamByName('vendedor').AsInteger:=Vendedor;
      Form.QY02.Open;

      Form.frxReport2.Variables['TITULO']:=QuotedStr('NFSe no período.');
      Form.frxReport2.Variables['USUARIO']:=QuotedStr(ApelidoUsuario(Req));
      Form.frxReport2.Variables['HEADER1']:=QuotedStr(Emp(DM,'EMP_NOME'));
      Form.frxReport2.Variables['HEADER2']:=QuotedStr(Emp(DM,'EMP_FONE1')+' - '+Emp(DM,'EMP_EMAIL'));
      Form.frxReport2.Variables['HEADER3']:=QuotedStr(Emp(DM,'EMP_CNPJ'));
      Form.frxReport2.Variables['DATAINICIAL']:=QuotedStr(FormatDateTime('dd"/"mm"/"yyyy',DataInicial));
      Form.frxReport2.Variables['DATAFINAL']:=QuotedStr(FormatDateTime('dd"/"mm"/"yyyy',DataFinal));
      Form.frxReport2.Variables['STATUS']:=QuotedStr(Status);
      Form.frxReport2.Variables['CLI_CODIGO']:=QuotedStr(ift(Cliente<>0,IntToStr(Cliente),''));
      Form.frxReport2.Variables['CLI_NOME']:=QuotedStr(Campo('CLI_NOME'));
      Form.frxReport2.Variables['VEN_CODIGO']:=QuotedStr(ift(Vendedor<>0,IntToStr(Vendedor),''));
      Form.frxReport2.Variables['VEN_NOME']:=QuotedStr(Campo('VEN_NOME'));

      CarregarLogoSVGFast(DM,Form.frxReport2); //logo da empresa no Picture1 (no Firenet era pelo script).
      Result:=RetornoOK(TJSONString.Create(ExportarRelatorioBase64(Form.frxReport2,Form.frxPDFExport1)));
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(rel01) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    FreeAndNil(Form);
  end;
end;

//###### ARQUIVOS XML #######

function ArquivosDaNfse(DM: TDMFirenet; const Pasta: String): TStringDynArray;
//mascaras do FormNfseArquivosXML do Firenet: <codigo 10>-dps.xml e <chave>-*.xml.
var
  Lista: TStringList;
  Arq, Chave: String;
begin
  Lista:=TStringList.Create;
  try
    Lista.Sorted:=True;
    Lista.Duplicates:=dupIgnore;
    if TDirectory.Exists(Pasta) then
    begin
      for Arq in TDirectory.GetFiles(Pasta,CodigoArquivo(DM.TBNfseNFS_CODIGO.Value)+'-dps.xml') do Lista.Add(Arq);
      Chave:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value);
      if Chave<>'' then
      for Arq in TDirectory.GetFiles(Pasta,Chave+'-*.xml') do Lista.Add(Arq);
    end;
    Result:=Lista.ToStringArray;
  finally
    Lista.Free;
  end;
end;

function ArquivoValido(DM: TDMFirenet; const Nome: String): Boolean;
begin
  Result:=NomeSeguro(Nome) and SameText(ExtractFileExt(Nome),'.xml') and
          (SameText(Nome,CodigoArquivo(DM.TBNfseNFS_CODIGO.Value)+'-dps.xml') or
           ((Trim(DM.TBNfseNFS_CHAVEACESSO.Value)<>'') and Nome.StartsWith(Trim(DM.TBNfseNFS_CHAVEACESSO.Value)+'-')));
end;

function Arquivos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op arquivos: NFS_CODIGO. Lista os XMLs da NFS-e na pasta do mes da emissao (ArquivosXMLDaNFSe1Click). Devolve [{NOME, TAMANHO, DATA}].
var
  Lista: TJSONArray;
  Item: TJSONObject;
  Arq: String;
begin
  Lista:=nil;
  try
    AbrirNfse(DM,SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString));
    Lista:=TJSONArray.Create;
    for Arq in ArquivosDaNfse(DM,PastaDFe(Empresa,'nfses',DM.TBNfseNFS_DTEMISSAO.Value)) do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('NOME',ExtractFileName(Arq));
      Item.AddPair('TAMANHO',TJSONNumber.Create(TFile.GetSize(Arq)));
      Item.AddPair('DATA',FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss',TFile.GetLastWriteTime(Arq)));
      Lista.AddElement(Item);
    end;
    Result:=RetornoOK(Lista);
    Lista:=nil;
  except on ex:Exception do
    begin
      FreeAndNil(Lista);
      FormMain.Logar(PrefixLog+'(arquivos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ArquivoXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op xml: NFS_CODIGO e NOME (um dos arquivos da op arquivos). Devolve {NOME, ARQUIVO (base64)}.
var
  Retorno: TJSONObject;
  Nome, Arq: String;
begin
  try
    AbrirNfse(DM,SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString));
    Nome:=Trim(Req.ContentFields.Field('NOME').AsString);
    if not ArquivoValido(DM,Nome) then
    raise Exception.Create('Arquivo inválido.');
    Arq:=PastaDFe(Empresa,'nfses',DM.TBNfseNFS_DTEMISSAO.Value)+Nome;
    if not TFile.Exists(Arq) then
    raise Exception.Create('Arquivo não encontrado: '+Nome);
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('NOME',Nome);
    Retorno.AddPair('ARQUIVO',FileToBase64(Arq));
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(xml) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ZipNfse(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op zip: NFS_CODIGO. SalvarZIPXMLsComo1Click do FormNfse: os <chave>-NFSe.* da nota, so fora de aberto. Devolve {NOME, ARQUIVO}.
var
  Retorno: TJSONObject;
  Chave, Pasta, Arq: String;
  Arqs: TStringDynArray;
  Stream: TMemoryStream;
  Zip: TZipFile;
begin
  try
    AbrirNfse(DM,SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString));
    if DM.TBNfseNFS_STATUS.Value='A' then
    raise Exception.Create('NFS-e não finalizada ou cancelada.');
    Chave:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value);
    if Chave='' then
    raise Exception.Create('Esta NFS-e não tem chave de acesso.');
    Pasta:=PastaDFe(Empresa,'nfses',DM.TBNfseNFS_DTEMISSAO.Value);
    if not TDirectory.Exists(Pasta) then
    raise Exception.Create('O repositório desta NFS-e não foi localizado.');
    Arqs:=TDirectory.GetFiles(Pasta,Chave+'-NFSe.*');
    if Length(Arqs)=0 then
    raise Exception.Create('Nenhum arquivo XML desta NFS-e foi encontrado no servidor.');

    Stream:=TMemoryStream.Create;
    try
      Zip:=TZipFile.Create;
      try
        Zip.Open(Stream,zmWrite);
        for Arq in Arqs do
        Zip.Add(Arq,ExtractFileName(Arq));
        Zip.Close;
      finally
        Zip.Free;
      end;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('NOME',Chave+'.zip');
      Retorno.AddPair('ARQUIVO',StreamToBase64(Stream));
    finally
      Stream.Free;
    end;
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(zip) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AssociarXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op associarxml (AssociarArquivoXMLBaixado1Click): NFS_CODIGO e o arquivo XML (FormData, ate 5 MB). So nota fora de aberto e sem o
//<chave>-NFSe.xml na pasta; o Id do infNFSe do XML (sem o "NFS") tem de ser a chave da nota (VerificarChaveAcessoXML do Firenet). O
//arquivo e gravado como <chave>-NFSe.xml. Devolve a lista dos arquivos (op arquivos).
var
  Stream: TStream;
  Dados: TBytes;
  XML, Chave, ChaveXML, Pasta, Arquivo: String;
  M: TMatch;
begin
  try
    AbrirNfse(DM,SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString));
    if DM.TBNfseNFS_STATUS.Value='A' then
    raise Exception.Create('Esta NFS-e ainda está em aberto.');
    Chave:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value);
    if Chave='' then
    raise Exception.Create('Esta NFS-e não tem chave de acesso.');
    Pasta:=PastaDFe(Empresa,'nfses',DM.TBNfseNFS_DTEMISSAO.Value);
    Arquivo:=Chave+'-NFSe.xml';
    if TFile.Exists(Pasta+Arquivo) then
    raise Exception.Create('Já existe um arquivo associado a essa NFS-e ('+Arquivo+').');

    if (Req.RawWebRequest.Files.Count=0) or (Req.RawWebRequest.Files[0].Stream.Size<=0) then
    raise Exception.Create('Selecione o arquivo XML.');
    Stream:=Req.RawWebRequest.Files[0].Stream;
    if Stream.Size>TamanhoMaximoXML then
    raise Exception.Create('Arquivo muito grande para um XML de NFS-e.');
    SetLength(Dados,Stream.Size);
    Stream.Position:=0;
    Stream.ReadBuffer(Dados[0],Length(Dados));
    XML:=TEncoding.UTF8.GetString(Dados);

    //Id do infNFSe: "NFS" + chave de acesso.
    ChaveXML:='';
    M:=TRegEx.Match(XML,'<(?:\w+:)?infNFSe[^>]*\sId="([^"]*)"',[roIgnoreCase]);
    if M.Success then ChaveXML:=Copy(M.Groups[1].Value,4,MaxInt);
    if ChaveXML<>Chave then
    raise Exception.Create('A chave de acesso contida no XML é diferente da chave de acesso da NFS-e selecionada.');

    if not ForceDirectories(Pasta) then
    raise Exception.Create('Não foi possível criar a pasta da NFS-e.');
    TFile.WriteAllBytes(Pasta+Arquivo,Dados);
    FormMain.Logar(PrefixLog+'(associarxml) '+DM.TBNfseNFS_CODIGO.AsString+': '+Arquivo+' por '+ApelidoUsuario(Req));
    Result:=Arquivos(DM,Req,Empresa);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(associarxml) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### E-MAIL #######

function TrocarVariaveis(DM: TDMFirenet; const Texto: String): String;
//palavras-chave do texto padrao (GerarEmail do FormNfse).
begin
  Result:=Texto;
  Result:=StringReplace(Result,'|NFS_CODIGO|',Format('%.7d',[DM.TBNfseNFS_CODIGO.Value]),[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFS_CLIENTE|',IntToStr(DM.TBNfseNFS_CLIENTE.Value),[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFS_NOME|',DM.TBNfseNFS_TOMNOME.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFS_NUMERONOTA|',Format('%.7d',[DM.TBNfseNFS_NUMERONOTA.Value]),[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFS_PROTOCOLO|',DM.TBNfseNFS_PROTOCOLO.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFS_PROTOCOLODH|',DM.TBNfseNFS_PROTOCOLODH.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|EMP_NOME|',DM.TBEmpresaEMP_NOME.Value,[rfReplaceAll]);
  if DM.TBNfseNFS_STATUS.Value='F' then
  Result:=StringReplace(Result,'|NFS_STATUS|','EMITIDA',[rfReplaceAll]) else
  if DM.TBNfseNFS_STATUS.Value='C' then
  Result:=StringReplace(Result,'|NFS_STATUS|','CANCELADA - ('+DM.TBNfseNFS_CANCELAMENTOMOTIVO.Value+')',[rfReplaceAll]) else
  Result:=StringReplace(Result,'|NFS_STATUS|','',[rfReplaceAll]);
end;

function Email(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op email: NFS_CODIGO. EnviarNFSePorEmail1Click/GerarEmail do FormNfse: so NFS-e finalizada ou cancelada, com o <chave>-NFSe.xml na pasta.
//Devolve {EMAIL (campos da tela de envio do Angus), ANEXOS: [{NOME, ARQUIVO (base64), TIPO}]} com o XML e o DANFSE (PDF), na ordem do
//Firenet. Conta = a do vendedor da nota (VEN_EMAILCONTA); assunto = PAR_NFSEEMAILASSUNTO; destinatarios = CLI_EMAIL e CLI_EMAIL2. O
//envio e pela op enviar de firenet/emails.
var
  NFS_CODIGO, Conta, Assunto: Integer;
  Chave, ArquivoXML, Destinatarios: String;
  Dados, Retorno, Item: TJSONObject;
  Anexos: TJSONArray;

  procedure Juntar(const Email: String);
  begin
    if Trim(Email)='' then Exit;
    if Destinatarios<>'' then Destinatarios:=Destinatarios+',';
    Destinatarios:=Destinatarios+Trim(Email);
  end;

begin
  Dados:=nil;
  Anexos:=nil;
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(email) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    if (DM.TBNfseNFS_STATUS.Value<>'F') and (DM.TBNfseNFS_STATUS.Value<>'C') then
    raise Exception.Create('NFS-e não finalizada ou cancelada.');
    Chave:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value);
    ArquivoXML:=PastaDFe(Empresa,'nfses',DM.TBNfseNFS_DTEMISSAO.Value)+Chave+'-NFSe.xml';
    if (Chave='') or not TFile.Exists(ArquivoXML) then
    raise Exception.Create('Arquivo XML não encontrado.');
    DM.AbrirEmpresaParametros;

    Dados:=TJSONObject.Create;
    //cliente e destinatarios.
    Destinatarios:='';
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select CLI_NOME, CLI_EMAIL, CLI_EMAIL2 from CLIENTES where CLI_CODIGO=:cliente';
    DM.Query1.ParamByName('cliente').AsInteger:=DM.TBNfseNFS_CLIENTE.Value;
    DM.Query1.Open;
    Dados.AddPair('EMA_CLIENTE',DM.TBNfseNFS_CLIENTE.AsString);
    Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
    Juntar(DM.Query1.FieldByName('CLI_EMAIL').AsString);
    Juntar(DM.Query1.FieldByName('CLI_EMAIL2').AsString);
    Dados.AddPair('EMA_DESTINATARIOS',Destinatarios);

    //vendedor da nota e a conta de e-mail dele.
    Conta:=0;
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select VEN_NOME, VEN_EMAILCONTA from VENDEDORES where VEN_CODIGO=:vendedor';
    DM.Query1.ParamByName('vendedor').AsInteger:=DM.TBNfseNFS_VENDEDOR.Value;
    DM.Query1.Open;
    if not DM.Query1.IsEmpty then
    begin
      Dados.AddPair('EMA_VENDEDOR',DM.TBNfseNFS_VENDEDOR.AsString);
      Dados.AddPair('VEN_NOME',DM.Query1.FieldByName('VEN_NOME').AsString);
      Conta:=DM.Query1.FieldByName('VEN_EMAILCONTA').AsInteger;
    end;
    if Conta<>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select EMC_CODIGO, EMC_NOME, EMC_ASSINATURA, EMC_CONFIRMACAO from EMAILSCONTAS where EMC_CODIGO=:conta';
      DM.Query1.ParamByName('conta').AsInteger:=Conta;
      DM.Query1.Open;
      if not DM.Query1.IsEmpty then
      begin
        Dados.AddPair('EMA_EMAILCONTA',DM.Query1.FieldByName('EMC_CODIGO').AsString);
        Dados.AddPair('EMC_NOME',DM.Query1.FieldByName('EMC_NOME').AsString);
        Dados.AddPair('EMA_ASSINATURA',DM.Query1.FieldByName('EMC_ASSINATURA').AsString);
        Dados.AddPair('EMA_CONFIRMACAO',DM.Query1.FieldByName('EMC_CONFIRMACAO').AsString);
      end;
    end;

    //assunto padrao da NFS-e, com as variaveis trocadas.
    Assunto:=DM.TBParametrosPAR_NFSEEMAILASSUNTO.Value;
    if Assunto<>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select ASS_CODIGO, ASS_DESCRICAO, ASS_TEXTO, ASS_HTML from ASSUNTOS where ASS_CODIGO=:assunto';
      DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
      DM.Query1.Open;
      if not DM.Query1.IsEmpty then
      begin
        Dados.AddPair('EMA_ASSUNTO',DM.Query1.FieldByName('ASS_CODIGO').AsString);
        Dados.AddPair('ASS_DESCRICAO',DM.Query1.FieldByName('ASS_DESCRICAO').AsString);
        Dados.AddPair('EMA_MENSAGEM',TrocarVariaveis(DM,DM.Query1.FieldByName('ASS_TEXTO').AsString));
        Dados.AddPair('EMA_HTML',DM.Query1.FieldByName('ASS_HTML').AsString);
      end;
    end;
    DM.Query1.Close;

    Anexos:=TJSONArray.Create;
    Item:=TJSONObject.Create;
    Item.AddPair('NOME',Chave+'-NFSe.xml');
    Item.AddPair('ARQUIVO',FileToBase64(ArquivoXML));
    Item.AddPair('TIPO','application/xml');
    Anexos.AddElement(Item);
    Item:=TJSONObject.Create;
    Item.AddPair('NOME',Chave+'-NFSe.pdf');
    Item.AddPair('ARQUIVO',PDFDanfse(DM,NFS_CODIGO,ApelidoUsuario(Req)));
    Item.AddPair('TIPO','application/pdf');
    Anexos.AddElement(Item);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('EMAIL',Dados);
    Dados:=nil; //passou para o Retorno.
    Retorno.AddPair('ANEXOS',Anexos);
    Anexos:=nil;
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FreeAndNil(Dados);
      FreeAndNil(Anexos);
      FormMain.Logar(PrefixLog+'(email) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
