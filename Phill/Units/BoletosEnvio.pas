//Atualizacoes:
//2026.12.08 - Criada: envio do boleto por e-mail e por WhatsApp (EnviarBoletoPorEmail1Click/GerarEmail e EnviarBoletoPorWhatsApp1Click
//             do FormBoletos do Firenet), ops email e whatsapp de firenet/boletos.
//2026.12.08 - Selecao de boletos (FormBoletosSelecionar do Firenet): ops selecao, imprimirselecao, gruposselecao e emailselecao.
unit BoletosEnvio;

//##############################################################################
// E-mail: a op email de firenet/boletos devolve os campos da tela de envio   //
// do Angus ja preenchidos, como o GerarEmail do Firenet: conta de e-mail do  //
// vendedor do usuario (VEN_EMAILCONTA do VendedorUsuario), assunto           //
// PAR_BOLETOSEMAILASSUNTO com as variaveis trocadas, destinatarios           //
// CLI_EMAIL e CLI_EMAIL2, e o PDF do boleto sem o recibo de entrega (o       //
// Firenet usava o GerarBoleto(False)). O envio e a op enviar de              //
// firenet/emails.                                                            //
// WhatsApp: a op whatsapp devolve a mensagem padrao (PAR_BOLETOSZAPASSUNTO); //
// o envio e a op enviarboleto de firenet/whatsapp (PDF pelo PAR_BOLETOPADRAO,//
// como no Firenet).                                                          //
// Variaveis: |BOL_CODIGO|, |BOL_CLIENTE|, |BOL_NOME|, |BOL_OBSERVACOES|,     //
// |BOL_DTVENCIMENTO| e |EMP_NOME|.                                           //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Email(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function MensagemWhatsApp(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Selecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ImprimirSelecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function GruposSelecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function EmailSelecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//usadas tambem pela op enviarboletos de firenet/whatsapp.
function LerCodigos(Req: THorseRequest): TArray<Integer>;
function ListaCodigos(const Codigos: TArray<Integer>): String;
procedure ConferirSelecao(DM: TDMFirenet; const Codigos: TArray<Integer>; Cliente: Integer; const Acao: String);
function MensagemSelecao(DM: TDMFirenet; Assunto, Cliente: Integer; const Codigos: TArray<Integer>; out Nome: String): String;

implementation
uses System.Classes, System.NetEncoding, DataSet.Serialize, Main, Funcoes, FuncoesFirenet, Firenet.Boletos, EmailEnvio;

const
  PrefixLog='BOLETOS.ENVIO: ';

type
  TDadosBoleto=record
    Codigo, Cliente: Integer;
    Nome, Observacoes, Vencimento, Empresa: String;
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

function LerBoleto(DM: TDMFirenet; BOL_CODIGO: Integer): TDadosBoleto;
//abre o boleto, a empresa e os parametros, e guarda o que as variaveis usam (o PDFBoleto reabre as tabelas depois).
begin
  if BOL_CODIGO=0 then
  raise Exception.Create('Nenhum boleto selecionado.');
  DM.TBBoletos.Close;
  DM.TBBoletos.ParamByName('codigo').AsInteger:=BOL_CODIGO;
  DM.TBBoletos.Open;
  if DM.TBBoletos.IsEmpty then
  raise Exception.Create('Nenhum boleto selecionado.');
  DM.AbrirEmpresaParametros;
  Result.Codigo:=BOL_CODIGO;
  Result.Cliente:=DM.TBBoletosBOL_CLIENTE.Value;
  Result.Nome:=DM.TBBoletosBOL_NOME.Value;
  Result.Observacoes:=DM.TBBoletosBOL_OBSERVACOES.AsString;
  Result.Vencimento:=FormatDateTime('dd/mm/yyyy',DM.TBBoletosBOL_DTVENCIMENTO.Value);
  Result.Empresa:=DM.TBEmpresaEMP_NOME.Value;
end;

function TrocarVariaveis(const B: TDadosBoleto; const Texto: String): String;
begin
  Result:=Texto;
  Result:=StringReplace(Result,'|BOL_CODIGO|',IntToStr(B.Codigo),[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_CLIENTE|',IntToStr(B.Cliente),[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_NOME|',B.Nome,[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_OBSERVACOES|',B.Observacoes,[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_DTVENCIMENTO|',B.Vencimento,[rfReplaceAll]);
  Result:=StringReplace(Result,'|EMP_NOME|',B.Empresa,[rfReplaceAll]);
end;

function Email(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op email: BOL_CODIGO. Devolve {EMAIL (campos da tela de envio), ANEXOS: [{NOME, ARQUIVO (base64), TIPO}]}.
var
  B: TDadosBoleto;
  Vendedor, Conta, Assunto: Integer;
  NomeVendedor, Destinatarios: String;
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
    B:=LerBoleto(DM,SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(email) '+B.Codigo.ToString);
    Assunto:=DM.TBParametrosPAR_BOLETOSEMAILASSUNTO.Value;

    Dados:=TJSONObject.Create;
    //cliente e destinatarios.
    Destinatarios:='';
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select CLI_NOME, CLI_EMAIL, CLI_EMAIL2 from CLIENTES where CLI_CODIGO=:cliente';
    DM.Query1.ParamByName('cliente').AsInteger:=B.Cliente;
    DM.Query1.Open;
    Dados.AddPair('EMA_CLIENTE',B.Cliente.ToString);
    Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
    Juntar(DM.Query1.FieldByName('CLI_EMAIL').AsString);
    Juntar(DM.Query1.FieldByName('CLI_EMAIL2').AsString);
    Dados.AddPair('EMA_DESTINATARIOS',Destinatarios);

    //vendedor do usuario e a conta de e-mail dele (DM.UsuarioVendedor do Firenet).
    Conta:=0;
    Vendedor:=VendedorUsuario(DM,Req,NomeVendedor);
    if Vendedor<>0 then
    begin
      Dados.AddPair('EMA_VENDEDOR',Vendedor.ToString);
      Dados.AddPair('VEN_NOME',NomeVendedor);
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select VEN_EMAILCONTA from VENDEDORES where VEN_CODIGO=:vendedor';
      DM.Query1.ParamByName('vendedor').AsInteger:=Vendedor;
      DM.Query1.Open;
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

    //assunto padrao dos boletos, com as variaveis trocadas.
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
        Dados.AddPair('EMA_MENSAGEM',TrocarVariaveis(B,DM.Query1.FieldByName('ASS_TEXTO').AsString));
        Dados.AddPair('EMA_HTML',DM.Query1.FieldByName('ASS_HTML').AsString);
      end;
    end;
    DM.Query1.Close;

    //PDF do boleto sem o recibo de entrega, como o GerarBoleto(False) do GerarEmail.
    Anexos:=TJSONArray.Create;
    Item:=TJSONObject.Create;
    Item.AddPair('NOME','Boleto_'+B.Codigo.ToString+'.pdf');
    Item.AddPair('ARQUIVO',PDFBoleto(DM,B.Codigo,'N'));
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

function MensagemWhatsApp(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op whatsapp: BOL_CODIGO. Devolve {BOL_CLIENTE, MENSAGEM (PAR_BOLETOSZAPASSUNTO com as variaveis trocadas; vazia sem o parametro)}.
var
  B: TDadosBoleto;
  Assunto: Integer;
  Mensagem: String;
  Dados: TJSONObject;
begin
  try
    B:=LerBoleto(DM,SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString));
    Mensagem:='';
    Assunto:=DM.TBParametrosPAR_BOLETOSZAPASSUNTO.Value;
    if Assunto<>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select ASS_TEXTO from ASSUNTOS where ASS_CODIGO=:assunto';
      DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
      DM.Query1.Open;
      if not DM.Query1.IsEmpty then
      Mensagem:=TrocarVariaveis(B,DM.Query1.FieldByName('ASS_TEXTO').AsString);
      DM.Query1.Close;
    end;

    Dados:=TJSONObject.Create;
    Dados.AddPair('BOL_CLIENTE',TJSONNumber.Create(B.Cliente));
    Dados.AddPair('MENSAGEM',Mensagem);
    Result:=RetornoOK(Dados);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(whatsapp) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//##############################################################################
// Selecao de boletos (FormBoletosSelecionar do Firenet).                     //
// selecao (livre): os boletos dos filtros (PngBitBtn7Click). As grades de    //
// disponiveis/selecionados ficam no Angus.                                   //
// imprimirselecao: PDF de todos os selecionados (PngBitBtn1Click), so de uma //
// conta bancaria.                                                            //
// gruposselecao (livre): os selecionados agrupados por cliente, com os       //
// e-mails e o fone 1 de cada um, para o Angus conferir e enviar um a um.     //
// emailselecao: envia o e-mail de um cliente com o PDF dos boletos dele      //
// (GerarEmail + EnviarEmailAutomaticoACBrBoletos) e grava no historico. O    //
// WhatsApp e a op enviarboletos de firenet/whatsapp (GerarZap).              //
// Nas mensagens, como no Firenet: |BOL_CODIGO| = os codigos, |BOL_NOME| =    //
// nome do cliente, |BOL_OBSERVACOES| e |BOL_DTVENCIMENTO| = 'Ver anexo'.     //
//##############################################################################

function ApelidoUsuario(Req: THorseRequest): String;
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

function LerCodigos(Req: THorseRequest): TArray<Integer>;
//CODIGOS: lista separada por virgula (so numeros, sem repetir, ate 500).
var Parte: String; N, M: Integer; Repetido: Boolean;
begin
  Result:=[];
  for Parte in Req.ContentFields.Field('CODIGOS').AsString.Split([',',';',' ']) do
  begin
    N:=SoNumeros(Parte);
    Repetido:=False;
    for M in Result do if M=N then Repetido:=True;
    if (N>0) and not Repetido then Result:=Result+[N];
  end;
  if Length(Result)=0 then
  raise Exception.Create('Nenhum boleto selecionado.');
  if Length(Result)>500 then
  raise Exception.Create('Selecione até 500 boletos de cada vez.');
end;

function ListaCodigos(const Codigos: TArray<Integer>): String;
var N: Integer;
begin
  Result:='';
  for N in Codigos do
  begin
    if Result<>'' then Result:=Result+',';
    Result:=Result+IntToStr(N);
  end;
end;

procedure ConferirSelecao(DM: TDMFirenet; const Codigos: TArray<Integer>; Cliente: Integer; const Acao: String);
//todos existem, sao de uma conta so (como no Firenet) e, com Cliente, sao todos dele.
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select count(*) as QTDE, count(distinct BOL_CONTA) as CONTAS, min(BOL_CLIENTE) as CLI1, max(BOL_CLIENTE) as CLI2 '+
                      'from BOLETOS where BOL_CODIGO in ('+ListaCodigos(Codigos)+')'; //so inteiros (LerCodigos).
  DM.Query1.Open;
  if DM.Query1.FieldByName('QTDE').AsInteger<>Length(Codigos) then
  raise Exception.Create('Um ou mais boletos selecionados não foram encontrados.');
  if DM.Query1.FieldByName('CONTAS').AsInteger>1 then
  raise Exception.Create('Não é possível '+Acao+' boletos de várias contas simultaneamente.');
  if (Cliente<>0) and ((DM.Query1.FieldByName('CLI1').AsInteger<>Cliente) or (DM.Query1.FieldByName('CLI2').AsInteger<>Cliente)) then
  raise Exception.Create('Os boletos não são todos do cliente '+Cliente.ToString+'.');
  DM.Query1.Close;
end;

function MensagemSelecao(DM: TDMFirenet; Assunto, Cliente: Integer; const Codigos: TArray<Integer>; out Nome: String): String;
//texto do assunto com as variaveis da selecao (GerarEmail/GerarZap do FormBoletosSelecionar). Vazio sem o assunto.
begin
  DM.AbrirEmpresaParametros;
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select CLI_NOME from CLIENTES where CLI_CODIGO=:cliente';
  DM.Query1.ParamByName('cliente').AsInteger:=Cliente;
  DM.Query1.Open;
  Nome:=DM.Query1.FieldByName('CLI_NOME').AsString;
  Result:='';
  if Assunto<>0 then
  begin
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select ASS_TEXTO from ASSUNTOS where ASS_CODIGO=:assunto';
    DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
    DM.Query1.Open;
    Result:=DM.Query1.FieldByName('ASS_TEXTO').AsString;
  end;
  DM.Query1.Close;
  Result:=StringReplace(Result,'|BOL_CODIGO|',ListaCodigos(Codigos),[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_CLIENTE|',IntToStr(Cliente),[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_NOME|',Nome,[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_OBSERVACOES|','Ver anexo',[rfReplaceAll]);
  Result:=StringReplace(Result,'|BOL_DTVENCIMENTO|','Ver anexo',[rfReplaceAll]);
  Result:=StringReplace(Result,'|EMP_NOME|',DM.TBEmpresaEMP_NOME.Value,[rfReplaceAll]);
end;

function Selecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op selecao: DATA (CADASTRO, VENCIMENTO ou PAGAMENTO), DATAINICIAL/DATAFINAL (aaaa-mm-dd), STATUS (TODOS, ABERTOS, BAIXADOS,
//CANCELADOS), BOL_CLIENTE, BOL_CONTA e BOL_CODIGO. Filtros do PngBitBtn7Click, por parametro.
var
  Where, Data, Status: String;
  Cliente, Conta, Codigo: Integer;
begin
  try
    if (Trim(Req.ContentFields.Field('DATAINICIAL').AsString)='') or (Trim(Req.ContentFields.Field('DATAFINAL').AsString)='') then
    raise Exception.Create('Digite as datas inicial e final.');
    Data:=UpperCase(Trim(Req.ContentFields.Field('DATA').AsString));
    Status:=UpperCase(Trim(Req.ContentFields.Field('STATUS').AsString));
    Cliente:=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    Conta:=SoNumeros(Req.ContentFields.Field('BOL_CONTA').AsString);
    Codigo:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);

    if Data='CADASTRO' then Where:='BOL_DTCADASTRO between :datainicial and :datafinal' else
    if Data='PAGAMENTO' then Where:='BOL_DTPAGAMENTO between :datainicial and :datafinal' else
    Where:='BOL_DTVENCIMENTO between :datainicial and :datafinal';
    if Status='ABERTOS' then Where:=Where+' and BOL_STATUS=''A''' else
    if Status='BAIXADOS' then Where:=Where+' and BOL_STATUS=''B''' else
    if Status='CANCELADOS' then Where:=Where+' and BOL_STATUS=''C''';
    if Cliente<>0 then Where:=Where+' and BOL_CLIENTE=:cliente';
    if Conta<>0 then Where:=Where+' and BOL_CONTA=:conta';
    if Codigo<>0 then Where:=Where+' and BOL_CODIGO=:codigo';

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select first 2000 BOL_CODIGO, BOL_CLIENTE, BOL_CONTA, BOL_DTVENCIMENTO, BOL_NOME, BOL_STATUS, BOL_VALORTOTAL, '+
                        'CON_BANCO, CON_NOME from BOLETOS left join CONTAS on BOL_CONTA=CON_CODIGO '+
                        'where '+Where+' order by BOL_NOME, BOL_DTVENCIMENTO';
    DM.Query1.ParamByName('datainicial').AsDate:=Req.ContentFields.Field('DATAINICIAL').AsDate;
    DM.Query1.ParamByName('datafinal').AsDate:=Req.ContentFields.Field('DATAFINAL').AsDate;
    if Cliente<>0 then DM.Query1.ParamByName('cliente').AsInteger:=Cliente;
    if Conta<>0 then DM.Query1.ParamByName('conta').AsInteger:=Conta;
    if Codigo<>0 then DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONArray);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(selecao) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ImprimirSelecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op imprimirselecao: CODIGOS. Um PDF com todos (PDFBoletos; recibo pelo PAR_BOLETOPADRAO, como o PngBitBtn1Click).
var Codigos: TArray<Integer>;
begin
  try
    Codigos:=LerCodigos(Req);
    ConferirSelecao(DM,Codigos,0,'imprimir');
    FormMain.Logar(PrefixLog+'(imprimirselecao) '+ListaCodigos(Codigos));
    Result:=RetornoOK(TJSONString.Create(PDFBoletos(DM,Codigos,'')));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(imprimirselecao) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function GruposSelecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op gruposselecao: CODIGOS. Devolve [{CLI_CODIGO, CLI_NOME, BOLETOS (codigos), QTDE, VALOR, EMAILS (CLI_EMAIL e CLI_EMAIL2), FONE (CLI_FONE1)}],
//um por cliente: o Firenet enviava um e-mail/WhatsApp por cliente.
var
  Codigos: TArray<Integer>;
  Lista: TJSONArray;
  Item: TJSONObject;
  Emails: String;
begin
  try
    Codigos:=LerCodigos(Req);
    ConferirSelecao(DM,Codigos,0,'enviar');
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select BOL_CLIENTE, CLI_NOME, CLI_EMAIL, CLI_EMAIL2, CLI_FONE1, list(BOL_CODIGO, '','') as BOLETOS, '+
                        'count(*) as QTDE, sum(BOL_VALORTOTAL) as VALOR from BOLETOS left join CLIENTES on BOL_CLIENTE=CLI_CODIGO '+
                        'where BOL_CODIGO in ('+ListaCodigos(Codigos)+') '+
                        'group by BOL_CLIENTE, CLI_NOME, CLI_EMAIL, CLI_EMAIL2, CLI_FONE1 order by CLI_NOME';
    DM.Query1.Open;
    Lista:=TJSONArray.Create;
    while not DM.Query1.Eof do
    begin
      Emails:=Trim(DM.Query1.FieldByName('CLI_EMAIL').AsString);
      if Trim(DM.Query1.FieldByName('CLI_EMAIL2').AsString)<>'' then
      begin
        if Emails<>'' then Emails:=Emails+',';
        Emails:=Emails+Trim(DM.Query1.FieldByName('CLI_EMAIL2').AsString);
      end;
      Item:=TJSONObject.Create;
      Item.AddPair('CLI_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('BOL_CLIENTE').AsInteger));
      Item.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
      Item.AddPair('BOLETOS',DM.Query1.FieldByName('BOLETOS').AsString);
      Item.AddPair('QTDE',TJSONNumber.Create(DM.Query1.FieldByName('QTDE').AsInteger));
      Item.AddPair('VALOR',TJSONNumber.Create(DM.Query1.FieldByName('VALOR').AsCurrency));
      Item.AddPair('EMAILS',Emails);
      Item.AddPair('FONE',Trim(DM.Query1.FieldByName('CLI_FONE1').AsString));
      Lista.AddElement(Item);
      DM.Query1.Next;
    end;
    DM.Query1.Close;
    Result:=RetornoOK(Lista);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(gruposselecao) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function EmailSelecao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op emailselecao: CLIENTE, CODIGOS (os boletos dele) e DESTINATARIOS. GerarEmail + EnviarEmailAutomaticoACBrBoletos do Firenet: conta
//de e-mail e vendedor do usuario, assunto PAR_BOLETOSEMAILASSUNTO e o PDF BoletosCLI_<cliente>.pdf. Grava no historico (EMAILS) com
//EMA_ENVIADO=N, envia e marca S, como a op enviar de firenet/emails.
var
  Codigos: TArray<Integer>;
  Cliente, Vendedor, Conta, Assunto, Codigo: Integer;
  Destinatarios, NomeVendedor, NomeCliente, Mensagem, Assinatura, Confirmacao, HTML, Titulo, NomePDF, Apelido: String;
  Anexo: TAnexoEmail;
  B64: TBase64Encoding;
  Bytes: TBytes;
begin
  Anexo.Dados:=nil;
  try
    try
      Cliente:=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
      Codigos:=LerCodigos(Req);
      Destinatarios:=Trim(Req.ContentFields.Field('DESTINATARIOS').AsString);
      if Cliente=0 then raise Exception.Create('Cliente não informado.');
      if Destinatarios='' then raise Exception.Create('Nenhum e-mail especificado no cadastro do cliente '+Cliente.ToString+'.');
      ConferirEmails(Destinatarios,'os destinatários',True);
      if Length(Destinatarios)>300 then raise Exception.Create('Os destinatários podem ter até 300 caracteres.');
      ConferirSelecao(DM,Codigos,Cliente,'enviar');

      //vendedor do usuario e a conta de e-mail dele (DM.UsuarioVendedor do Firenet).
      Vendedor:=VendedorUsuario(DM,Req,NomeVendedor);
      if Vendedor=0 then raise Exception.Create('O usuário não é vendedor: o e-mail sai pela conta de e-mail do vendedor do usuário.');
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select VEN_EMAILCONTA, EMC_ASSINATURA, EMC_CONFIRMACAO from VENDEDORES '+
                          'left join EMAILSCONTAS on VEN_EMAILCONTA=EMC_CODIGO where VEN_CODIGO=:vendedor';
      DM.Query1.ParamByName('vendedor').AsInteger:=Vendedor;
      DM.Query1.Open;
      Conta:=DM.Query1.FieldByName('VEN_EMAILCONTA').AsInteger;
      Assinatura:=DM.Query1.FieldByName('EMC_ASSINATURA').AsString;
      Confirmacao:=DM.Query1.FieldByName('EMC_CONFIRMACAO').AsString;
      DM.Query1.Close;
      if Conta=0 then raise Exception.Create('O vendedor '+NomeVendedor+' não tem conta de e-mail no cadastro.');

      //assunto padrao dos boletos.
      DM.AbrirEmpresaParametros;
      Assunto:=DM.TBParametrosPAR_BOLETOSEMAILASSUNTO.Value;
      if Assunto=0 then raise Exception.Create('Informe o assunto do e-mail dos boletos nos parâmetros (PAR_BOLETOSEMAILASSUNTO).');
      DM.Query1.SQL.Text:='select ASS_DESCRICAO, ASS_HTML from ASSUNTOS where ASS_CODIGO=:assunto';
      DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then raise Exception.Create('Assunto '+Assunto.ToString+' do e-mail dos boletos não encontrado.');
      Titulo:=DM.Query1.FieldByName('ASS_DESCRICAO').AsString;
      if DM.Query1.FieldByName('ASS_HTML').AsString='N' then HTML:='N' else HTML:='S';
      DM.Query1.Close;
      Mensagem:=MensagemSelecao(DM,Assunto,Cliente,Codigos,NomeCliente);

      //PDF dos boletos do cliente (GerarBoletosFast).
      NomePDF:='BoletosCLI_'+AT(IntToStr(Cliente),'0',6,taRight)+'.pdf';
      Anexo.Nome:=NomePDF;
      Anexo.Dados:=TMemoryStream.Create;
      B64:=TBase64Encoding.Create(0);
      try
        Bytes:=B64.DecodeStringToBytes(PDFBoletos(DM,Codigos,''));
      finally
        B64.Free;
      end;
      if Length(Bytes)=0 then raise Exception.Create('O PDF dos boletos não foi gerado.');
      Anexo.Dados.WriteBuffer(Bytes[0],Length(Bytes));
      Anexo.Dados.Position:=0;

      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(emailselecao) cliente '+Cliente.ToString+', boletos '+ListaCodigos(Codigos)+' para '+Destinatarios+' por '+Apelido);

      //historico (EMAILS), como o GerarEmail do Firenet.
      DM.Query1.SQL.Text:='select gen_id(GEN_EMAILS,1) as CODIGO from RDB$DATABASE';
      DM.Query1.Open;
      Codigo:=DM.Query1.FieldByName('CODIGO').AsInteger;
      DM.Query1.Close;
      DM.Query1.SQL.Text:='insert into EMAILS (EMA_CODIGO, EMA_EMAILCONTA, EMA_CLIENTE, EMA_ASSUNTO, EMA_VENDEDOR, EMA_DESTINATARIOS, '+
        'EMA_COPIAOCULTA, EMA_CONFIRMACAO, EMA_HTML, EMA_MENSAGEM, EMA_ASSINATURA, EMA_ANEXO, EMA_ANEXO2, EMA_ANEXO3, EMA_ENVIADO, '+
        'EMA_DTCADASTRO, EMA_HRCADASTRO, EMA_DTATUALIZACAO, EMA_HRATUALIZACAO, EMA_DTULTENVIO, EMA_USUARIO) values (:codigo, :conta, '+
        ':cliente, :assunto, :vendedor, :destinatarios, '''', :confirmacao, :html, :mensagem, :assinatura, :anexo, '''', '''', '+
        '''N'', :data, :hora, :data, :hora, :data, :usuario)';
      DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
      DM.Query1.ParamByName('conta').AsInteger:=Conta;
      DM.Query1.ParamByName('cliente').AsInteger:=Cliente;
      DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
      DM.Query1.ParamByName('vendedor').AsInteger:=Vendedor;
      DM.Query1.ParamByName('destinatarios').AsString:=Destinatarios;
      if Confirmacao='S' then DM.Query1.ParamByName('confirmacao').AsString:='S' else DM.Query1.ParamByName('confirmacao').AsString:='N';
      DM.Query1.ParamByName('html').AsString:=HTML;
      DM.Query1.ParamByName('mensagem').AsWideMemo:=Mensagem;
      DM.Query1.ParamByName('assinatura').AsWideMemo:=Assinatura;
      DM.Query1.ParamByName('anexo').AsString:=NomePDF;
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('usuario').AsString:=Apelido;
      DM.Query1.ExecSQL;

      //envia: mensagem + assinatura, como no Firenet.
      try
        EnviarEmailConta(DM,Conta,Destinatarios,'',Titulo,Mensagem+Assinatura,HTML='S',Confirmacao='S',[Anexo]);
      except on ex:Exception do
        raise Exception.Create('O e-mail foi gravado no histórico (código '+Codigo.ToString+'), mas não foi enviado: '+ex.Message);
      end;
      DM.Query1.SQL.Text:='update EMAILS set EMA_ENVIADO=''S'' where EMA_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
      DM.Query1.ExecSQL;

      Result:=RetornoOK(TJSONString.Create('E-mail enviado para '+Destinatarios+' com o(s) boleto(s) '+ListaCodigos(Codigos)+'.'));
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(emailselecao) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    FreeAndNil(Anexo.Dados);
  end;
end;

end.
