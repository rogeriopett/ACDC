//Atualizacoes:
//2026.12.07 - Criada: envio da NF-e por e-mail e por WhatsApp (EnviarNFePorEmail1Click/GerarEmail e EnviarNFePorWhatsApp1Click do
//             FormNfe do Firenet): DANFE em PDF, XML autorizado (procNFe) e o PDF dos boletos das contas a receber da nota.
unit NfeEnvio;

//##############################################################################
// So NF-e autorizada (protocolo) e finalizada ou cancelada, com o            //
// <chave>-procNFe.xml na pasta do mes (PastaNfe), como no Firenet.           //
// E-mail: a op email de firenet/nfes devolve os campos da tela de envio do   //
// Angus ja preenchidos (conta do vendedor, PAR_NFEEMAILASSUNTO com as        //
// variaveis trocadas, destinatarios e PAR_NFEEMAILBCC) e os anexos; o envio  //
// e pela op enviar de firenet/emails.                                        //
// WhatsApp: a op whatsapp de firenet/nfes devolve a mensagem padrao          //
// (PAR_NFEZAPASSUNTO); o envio e a op enviarnfe de firenet/whatsapp, que usa //
// o ArquivosNfe daqui.                                                       //
// Variaveis do assunto: |NFE_CODIGO|, |NFE_CLIENTE|, |NFE_NOME|,             //
// |NFE_PROTOCOLO|, |NFE_PROTOCOLODH|, |NFE_CHAVEACESSO| e |EMP_NOME|.        //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

type
  TArquivosNfe=record
    NomePDF, PDF: String;          //DANFE
    NomeXML, XML: String;          //procNFe
    NomeBoletos, Boletos: String;  //vazio quando a nota nao tem boletos
  end;

function Email(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function MensagemWhatsApp(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ArquivosNfe(DM: TDMFirenet; const Empresa: String; NFE_CODIGO: Integer): TArquivosNfe;

implementation
uses System.Classes, System.IOUtils, Main, Funcoes, NfeComum, NfeImpressao, Firenet.Boletos;

const
  PrefixLog='NFE.ENVIO: ';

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

function ArquivoXMLNfe(DM: TDMFirenet; const Empresa: String; NFE_CODIGO: Integer): String;
//abre a NF-e, confere se pode ser enviada (checagens do EnviarNFePorEmail1Click/EnviarNFePorWhatsApp1Click) e devolve o procNFe.
begin
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then
  raise Exception.Create('Nenhuma NFe selecionada.');
  if Trim(DM.TBNfeNFE_PROTOCOLO.Value)='' then
  raise Exception.Create('NFe ainda não autorizada.');
  if (DM.TBNfeNFE_STATUS.Value<>'F') and (DM.TBNfeNFE_STATUS.Value<>'C') then
  raise Exception.Create('NFe não finalizada ou cancelada.');
  Result:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value)+Trim(DM.TBNfeNFE_CHAVEACESSO.Value)+'-procNFe.xml';
  if not TFile.Exists(Result) then
  raise Exception.Create('Arquivo XML não encontrado.');
  DM.AbrirEmpresaParametros;
end;

function TrocarVariaveis(DM: TDMFirenet; const Texto: String): String;
begin
  Result:=Texto;
  Result:=StringReplace(Result,'|NFE_CODIGO|',IntToStr(DM.TBNfeNFE_CODIGO.Value),[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFE_CLIENTE|',IntToStr(DM.TBNfeNFE_CLIENTE.Value),[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFE_NOME|',DM.TBNfeNFE_NOME.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFE_PROTOCOLO|',DM.TBNfeNFE_PROTOCOLO.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFE_PROTOCOLODH|',DM.TBNfeNFE_PROTOCOLODH.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|NFE_CHAVEACESSO|',DM.TBNfeNFE_CHAVEACESSO.Value,[rfReplaceAll]);
  Result:=StringReplace(Result,'|EMP_NOME|',DM.TBEmpresaEMP_NOME.Value,[rfReplaceAll]);
end;

function ArquivosNfe(DM: TDMFirenet; const Empresa: String; NFE_CODIGO: Integer): TArquivosNfe;
//DANFE, procNFe e, se as contas a receber da nota (NFE-<codigo>/%) tiverem boleto, um PDF so com todos eles (GerarBoletosFast).
var
  ArquivoXML, Chave: String;
  Boletos: TArray<Integer>;
begin
  ArquivoXML:=ArquivoXMLNfe(DM,Empresa,NFE_CODIGO);
  Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
  Result.NomeXML:=Chave+'-procNFe.xml';
  Result.XML:=FileToBase64(ArquivoXML);
  Result.NomePDF:=Chave+'.pdf';

  //boletos antes do DANFE: o PDFDanfe reabre as tabelas da nota.
  Boletos:=[];
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select distinct REE_BOLETO from RECEBER where REE_NUMDOCTO like :docto and coalesce(REE_BOLETO,0)>0';
  DM.Query1.ParamByName('docto').AsString:='NFE-'+IntToStr(NFE_CODIGO)+'/%';
  DM.Query1.Open;
  while not DM.Query1.Eof do
  begin
    Boletos:=Boletos+[DM.Query1.FieldByName('REE_BOLETO').AsInteger];
    DM.Query1.Next;
  end;
  DM.Query1.Close;
  Result.NomeBoletos:='';
  Result.Boletos:='';
  if Length(Boletos)>0 then
  begin
    Result.NomeBoletos:='Boletos_'+Chave+'.pdf';
    Result.Boletos:=PDFBoletos(DM,Boletos,'');
  end;

  Result.PDF:=PDFDanfe(DM,NFE_CODIGO);
end;

function Email(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op email: NFE_CODIGO. GerarEmail do FormNfe: devolve {EMAIL (campos da tela de envio), ANEXOS: [{NOME, ARQUIVO (base64), TIPO}]}.
//Conta = a do vendedor da nota (VEN_EMAILCONTA); assunto = PAR_NFEEMAILASSUNTO; destinatarios = CLI_EMAIL, CLI_EMAIL2 e, com
//PAR_NFEEMAILTRANSP=S, o NFE_TRANSPEMAIL; copia oculta = PAR_NFEEMAILBCC. Anexos na ordem do Firenet: XML, DANFE e boletos.
var
  NFE_CODIGO, Conta, Assunto: Integer;
  Destinatarios: String;
  Arqs: TArquivosNfe;
  Dados, Retorno: TJSONObject;
  Anexos: TJSONArray;

  procedure Juntar(const Email: String);
  begin
    if Trim(Email)='' then Exit;
    if Destinatarios<>'' then Destinatarios:=Destinatarios+',';
    Destinatarios:=Destinatarios+Trim(Email);
  end;

  procedure Anexar(const Nome, Arquivo, Tipo: String);
  var Item: TJSONObject;
  begin
    if Arquivo='' then Exit;
    Item:=TJSONObject.Create;
    Item.AddPair('NOME',Nome);
    Item.AddPair('ARQUIVO',Arquivo);
    Item.AddPair('TIPO',Tipo);
    Anexos.AddElement(Item);
  end;

begin
  Dados:=nil;
  Anexos:=nil;
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(email) '+NFE_CODIGO.ToString);
    Arqs:=ArquivosNfe(DM,Empresa,NFE_CODIGO);

    Dados:=TJSONObject.Create;
    //cliente e destinatarios.
    Destinatarios:='';
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select CLI_NOME, CLI_EMAIL, CLI_EMAIL2 from CLIENTES where CLI_CODIGO=:cliente';
    DM.Query1.ParamByName('cliente').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
    DM.Query1.Open;
    Dados.AddPair('EMA_CLIENTE',DM.TBNfeNFE_CLIENTE.AsString);
    Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
    Juntar(DM.Query1.FieldByName('CLI_EMAIL').AsString);
    Juntar(DM.Query1.FieldByName('CLI_EMAIL2').AsString);
    if DM.TBParametrosPAR_NFEEMAILTRANSP.Value='S' then Juntar(DM.TBNfeNFE_TRANSPEMAIL.Value);
    Dados.AddPair('EMA_DESTINATARIOS',Destinatarios);
    Dados.AddPair('EMA_COPIAOCULTA',Trim(DM.TBParametrosPAR_NFEEMAILBCC.Value));

    //vendedor da nota e a conta de e-mail dele.
    Conta:=0;
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select VEN_NOME, VEN_EMAILCONTA from VENDEDORES where VEN_CODIGO=:vendedor';
    DM.Query1.ParamByName('vendedor').AsInteger:=DM.TBNfeNFE_VENDEDOR.Value;
    DM.Query1.Open;
    if not DM.Query1.IsEmpty then
    begin
      Dados.AddPair('EMA_VENDEDOR',DM.TBNfeNFE_VENDEDOR.AsString);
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

    //assunto padrao da NF-e, com as variaveis trocadas.
    Assunto:=DM.TBParametrosPAR_NFEEMAILASSUNTO.Value;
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
    Anexar(Arqs.NomeXML,Arqs.XML,'application/xml');
    Anexar(Arqs.NomePDF,Arqs.PDF,'application/pdf');
    Anexar(Arqs.NomeBoletos,Arqs.Boletos,'application/pdf');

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

function MensagemWhatsApp(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op whatsapp: NFE_CODIGO. Confere se a nota pode ser enviada e devolve {NFE_CLIENTE, NFE_FONE1, MENSAGEM (PAR_NFEZAPASSUNTO com as
//variaveis trocadas; vazia sem o parametro), BOLETOS (S/N)}. O envio e a op enviarnfe de firenet/whatsapp.
var
  NFE_CODIGO, Assunto: Integer;
  Mensagem: String;
  Dados: TJSONObject;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    ArquivoXMLNfe(DM,Empresa,NFE_CODIGO);

    Mensagem:='';
    Assunto:=DM.TBParametrosPAR_NFEZAPASSUNTO.Value;
    if Assunto<>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select ASS_TEXTO from ASSUNTOS where ASS_CODIGO=:assunto';
      DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
      DM.Query1.Open;
      if not DM.Query1.IsEmpty then
      Mensagem:=TrocarVariaveis(DM,DM.Query1.FieldByName('ASS_TEXTO').AsString);
      DM.Query1.Close;
    end;

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select count(*) from RECEBER where REE_NUMDOCTO like :docto and coalesce(REE_BOLETO,0)>0';
    DM.Query1.ParamByName('docto').AsString:='NFE-'+IntToStr(NFE_CODIGO)+'/%';
    DM.Query1.Open;

    Dados:=TJSONObject.Create;
    Dados.AddPair('NFE_CLIENTE',TJSONNumber.Create(DM.TBNfeNFE_CLIENTE.Value));
    Dados.AddPair('NFE_FONE1',DM.TBNfeNFE_FONE1.Value);
    Dados.AddPair('MENSAGEM',Mensagem);
    if DM.Query1.Fields[0].AsInteger>0 then Dados.AddPair('BOLETOS','S') else Dados.AddPair('BOLETOS','N');
    DM.Query1.Close;
    Result:=RetornoOK(Dados);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(whatsapp) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
