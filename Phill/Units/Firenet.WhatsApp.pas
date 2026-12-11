//Atualizacoes:
//2026.12.01 - Criada: WhatsApp da empresa pelo Bon (Evolution API): situacao, conectar (QR Code), desconectar, telefones do cliente,
//             envio de mensagem e envio do boleto em PDF. Cada empresa conecta o proprio numero (instancia angus_<hash>).
//2026.12.02 - Op enviarvenda: pedido de vendas, orcamento ou pedido A5 em PDF (PDFVenda do VendasImpressao).
//2026.12.02 - Atendimento: o que e enviado pelo Angus vai para o historico (ZAPMENSAGENS, com usuario e vendedor), e o situacao/conectar
//             configuram o webhook da instancia (Bon.Webhook).
//2026.12.03 - A instancia passou a ser angus_<CNPJ da empresa> (NomeInstancia do WhatsAppBon).
//2026.12.07 - Conectar com RECRIAR=S (primeiro clique na tela): apaga e cria de novo a instancia que ja existia, para o numero novo
//             nao herdar os dados do anterior (TBonAPI.Conectar).
//2026.12.07 - Op enviarnfe: DANFE, XML e PDF dos boletos da NF-e (EnviarNFePorWhatsApp1Click do FormNfe; ArquivosNfe do NfeEnvio).
//2026.12.08 - op enviarboletos: boletos selecionados de um cliente num PDF so (GerarZap do FormBoletosSelecionar do Firenet).
unit Firenet.WhatsApp;

interface

uses Horse, System.JSON, System.SysUtils, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Situacao(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Conectar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Desconectar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Contato(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function EnviarTexto(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function EnviarBoleto(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function EnviarVenda(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function EnviarNfe(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function EnviarBoletos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

const
  PrefixLog='FIRENET.WHATSAPP: ';

implementation
uses Acessos, Funcoes, FuncoesFirenet, WhatsAppBon, WhatsAppConversas, Bon.Webhook, Firenet.Boletos, VendasImpressao, NfeEnvio, BoletosEnvio;

function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;
function ApelidoUsuario(Req: THorseRequest): String; forward;
procedure RegistrarEnvio(DM: TDMFirenet; Req: THorseRequest; const Envio: TBonEnvio; const Tipo, Texto, Arquivo, MimeType: String); forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/whatsapp', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: situacao e contato (leituras usadas pelas outras telas).
  RegistrarFuncao('firenet/whatsapp','conectar',    'WhatsApp','Conectar o número da empresa');
  RegistrarFuncao('firenet/whatsapp','desconectar', 'WhatsApp','Desconectar o número da empresa');
  RegistrarFuncao('firenet/whatsapp','enviartexto', 'WhatsApp','Enviar mensagem');
  RegistrarFuncao('firenet/whatsapp','enviarboleto','WhatsApp','Enviar boleto');
  RegistrarFuncao('firenet/whatsapp','enviarvenda', 'WhatsApp','Enviar pedido ou orçamento');
  RegistrarFuncao('firenet/whatsapp','enviarnfe',   'WhatsApp','Enviar NF-e');
  RegistrarFuncao('firenet/whatsapp','enviarboletos','WhatsApp','Enviar boletos selecionados');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
begin
  try
    try
      DM:=TDMFirenet.Create(nil);

      Operacao:=San(Req.ContentFields.Field('op').AsString);
      Empresa:=San(Req.ContentFields.Field('empresa').AsString);
      if Empresa='' then
      begin
        FormMain.Logar(PrefixLog+'sem empresa.');
        raise Exception.Create('Empresa não informada.');
      end;

      DM.SetarBancoEmpresa(Empresa);

      if Operacao='situacao'     then Res.Send( Situacao(DM,Req,Empresa)     ).Status(200) else
      if Operacao='conectar'     then Res.Send( Conectar(DM,Req,Empresa)     ).Status(200) else
      if Operacao='desconectar'  then Res.Send( Desconectar(DM,Req,Empresa)  ).Status(200) else
      if Operacao='contato'      then Res.Send( Contato(DM,Req)              ).Status(200) else
      if Operacao='enviartexto'  then Res.Send( EnviarTexto(DM,Req,Empresa)  ).Status(200) else
      if Operacao='enviarboleto' then Res.Send( EnviarBoleto(DM,Req,Empresa) ).Status(200) else
      if Operacao='enviarvenda'  then Res.Send( EnviarVenda(DM,Req,Empresa)  ).Status(200) else
      if Operacao='enviarnfe'    then Res.Send( EnviarNfe(DM,Req,Empresa)    ).Status(200) else
      if Operacao='enviarboletos' then Res.Send( EnviarBoletos(DM,Req,Empresa) ).Status(200) else
      begin
        FormMain.Logar(PrefixLog+'sem op.');
        raise Exception.Create('Recurso não encontrado.');
      end;

    except on ex:Exception do
      begin
        Retorno:=TJSONObject.Create;
        Retorno.AddPair('erro','S');
        Retorno.AddPair('token','valido');
        Retorno.AddPair('msg',ex.Message);
        Res.Send<TJSONObject>(Retorno).Status(404);
      end;
    end;
  finally
     FreeAndNil(DM);
  end;
end;

function Situacao(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//CONFIGURADO (S/N: o Phill tem a [BON] no Parametros.ini), ESTADO (open/close/connecting/inexistente), NUMERO e NOME do WhatsApp conectado.
var
  Bon: TBonAPI;
  Dados: TJSONObject;
  Estado, Numero, Nome: String;
begin
  Bon:=nil;
  try
    Dados:=TJSONObject.Create;
    try
      if not BonConfigurado then
      begin
        Dados.AddPair('CONFIGURADO','N');
        Dados.AddPair('ESTADO','');
      end else
      begin
        Bon:=TBonAPI.Create(Empresa);
        Estado:=Bon.Estado;
        Numero:='';
        Nome:='';
        if Estado=EstadoConectado then
        begin
          Bon.DadosConexao(Numero,Nome);
          ConferirWebhook(Bon,False); //instancias conectadas antes do atendimento.
        end;
        Dados.AddPair('CONFIGURADO','S');
        Dados.AddPair('ESTADO',Estado);
        Dados.AddPair('NUMERO',Numero);
        Dados.AddPair('NOME',Nome);
      end;
    except
      Dados.Free;
      raise;
    end;
    Result:=RetornoOK(Dados);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(situacao) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function Conectar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//cria a instancia da empresa e devolve o QR Code. A tela consulta a situacao ate ficar open. RECRIAR=S (primeiro clique): a instancia
//que ja existe e nao esta conectada e apagada e criada de novo; as renovacoes do QR Code vem sem o campo.
var Bon: TBonAPI;
begin
  Bon:=nil;
  try
    FormMain.Logar(PrefixLog+'(conectar) '+Empresa+' por '+ApelidoUsuario(Req));
    Bon:=TBonAPI.Create(Empresa);
    Result:=RetornoOK(Bon.Conectar(Req.ContentFields.Field('RECRIAR').AsString='S'));
    ConferirWebhook(Bon,True);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(conectar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function Desconectar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
var Bon: TBonAPI;
begin
  Bon:=nil;
  try
    FormMain.Logar(PrefixLog+'(desconectar) '+Empresa+' por '+ApelidoUsuario(Req));
    Bon:=TBonAPI.Create(Empresa);
    Bon.Desconectar;
    Result:=RetornoOK(TJSONString.Create('WhatsApp desconectado.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(desconectar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function Contato(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//nome e telefones do cliente (CLI_FONE1..3, os preenchidos) para a tela escolher o numero.
var
  CLIENTE, i: Integer;
  Dados: TJSONObject;
  Fones: TJSONArray;
  Fone: String;
begin
  try
    CLIENTE:=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
    if CLIENTE=0 then
    raise Exception.Create('Cliente não informado.');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select CLI_CODIGO, CLI_NOME, CLI_FONE1, CLI_FONE2, CLI_FONE3 from CLIENTES where CLI_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=CLIENTE;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');

    Dados:=TJSONObject.Create;
    Dados.AddPair('CLI_CODIGO',TJSONNumber.Create(CLIENTE));
    Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
    Fones:=TJSONArray.Create;
    Dados.AddPair('FONES',Fones);
    for i:=1 to 3 do
    begin
      Fone:=Trim(DM.Query1.FieldByName('CLI_FONE'+i.ToString).AsString);
      if Fone<>'' then Fones.Add(Fone);
    end;
    DM.Query1.Close;
    Result:=RetornoOK(Dados);

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function EnviarTexto(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//NUMERO e MENSAGEM.
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  Numero, Mensagem: String;
begin
  Bon:=nil;
  try
    Numero  :=Trim(Req.ContentFields.Field('NUMERO').AsString);
    Mensagem:=Req.ContentFields.Field('MENSAGEM').AsString;
    FormMain.Logar(PrefixLog+'(enviartexto) para '+Numero+' por '+ApelidoUsuario(Req));

    Bon:=TBonAPI.Create(Empresa);
    Envio:=Bon.EnviarTexto(Numero,Mensagem);
    RegistrarEnvio(DM,Req,Envio,'TEXTO',Mensagem,'','');
    Result:=RetornoOK(TJSONString.Create('Mensagem enviada para '+NumeroWhatsApp(Numero)+'.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviartexto) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function EnviarBoleto(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//BOL_CODIGO, NUMERO, MENSAGEM (legenda do PDF) e RECIBO (S/N/vazio, como o imprimir de firenet/boletos).
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  BOL_CODIGO: Integer;
  Numero, Mensagem, PDF: String;
begin
  Bon:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    Numero    :=Trim(Req.ContentFields.Field('NUMERO').AsString);
    Mensagem  :=Req.ContentFields.Field('MENSAGEM').AsString;
    if BOL_CODIGO=0 then
    raise Exception.Create('Boleto não informado.');
    FormMain.Logar(PrefixLog+'(enviarboleto) '+BOL_CODIGO.ToString+' para '+Numero+' por '+ApelidoUsuario(Req));

    Bon:=TBonAPI.Create(Empresa);
    NumeroWhatsApp(Numero); //confere o numero antes de gerar o PDF.
    Bon.ExigirConectado;
    PDF:=PDFBoleto(DM,BOL_CODIGO,San(Req.ContentFields.Field('RECIBO').AsString,3));
    Envio:=Bon.EnviarDocumento(Numero,Mensagem,'Boleto_'+BOL_CODIGO.ToString+'.pdf',PDF);
    RegistrarEnvio(DM,Req,Envio,'DOCUMENTO',Mensagem,'Boleto_'+BOL_CODIGO.ToString+'.pdf','application/pdf');
    Result:=RetornoOK(TJSONString.Create('Boleto enviado para '+NumeroWhatsApp(Numero)+'.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviarboleto) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function EnviarVenda(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//VED_CODIGO, NUMERO, MENSAGEM (legenda do PDF) e TIPO: PEDIDO, ORCAMENTO ou A5 (os do menu Imprimir que vao para o cliente).
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  VED_CODIGO: Integer;
  Numero, Mensagem, Tipo, Arquivo, PDF: String;
begin
  Bon:=nil;
  try
    VED_CODIGO:=SoNumeros(Req.ContentFields.Field('VED_CODIGO').AsString);
    Numero    :=Trim(Req.ContentFields.Field('NUMERO').AsString);
    Mensagem  :=Req.ContentFields.Field('MENSAGEM').AsString;
    Tipo      :=UpperCase(San(Req.ContentFields.Field('TIPO').AsString,3));
    if VED_CODIGO=0 then
    raise Exception.Create('Pedido não informado.');
    if Tipo='ORCAMENTO' then Arquivo:='Orcamento_' else
    if (Tipo='PEDIDO') or (Tipo='A5') then Arquivo:='Pedido_' else
    raise Exception.Create('Tipo de envio inválido: '+Tipo+'.');
    FormMain.Logar(PrefixLog+'(enviarvenda) '+Tipo+' '+VED_CODIGO.ToString+' para '+Numero+' por '+ApelidoUsuario(Req));

    Bon:=TBonAPI.Create(Empresa);
    NumeroWhatsApp(Numero); //confere o numero antes de gerar o PDF.
    Bon.ExigirConectado;
    PDF:=PDFVenda(DM,VED_CODIGO,Tipo,ApelidoUsuario(Req));
    Envio:=Bon.EnviarDocumento(Numero,Mensagem,Arquivo+VED_CODIGO.ToString+'.pdf',PDF);
    RegistrarEnvio(DM,Req,Envio,'DOCUMENTO',Mensagem,Arquivo+VED_CODIGO.ToString+'.pdf','application/pdf');
    if Tipo='ORCAMENTO' then
    Result:=RetornoOK(TJSONString.Create('Orçamento enviado para '+NumeroWhatsApp(Numero)+'.')) else
    Result:=RetornoOK(TJSONString.Create('Pedido enviado para '+NumeroWhatsApp(Numero)+'.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviarvenda) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function EnviarNfe(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//NFE_CODIGO, NUMERO e MENSAGEM (legenda do DANFE). EnviarNFePorWhatsApp1Click do FormNfe: o DANFE, o XML (procNFe) e, se as contas a
//receber da nota tiverem boleto, o PDF dos boletos (ArquivosNfe do NfeEnvio), um documento por mensagem.
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  NFE_CODIGO: Integer;
  Numero, Mensagem: String;
  Arqs: TArquivosNfe;
begin
  Bon:=nil;
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    Numero    :=Trim(Req.ContentFields.Field('NUMERO').AsString);
    Mensagem  :=Req.ContentFields.Field('MENSAGEM').AsString;
    if NFE_CODIGO=0 then
    raise Exception.Create('NF-e não informada.');
    FormMain.Logar(PrefixLog+'(enviarnfe) '+NFE_CODIGO.ToString+' para '+Numero+' por '+ApelidoUsuario(Req));

    Bon:=TBonAPI.Create(Empresa);
    NumeroWhatsApp(Numero); //confere o numero antes de gerar os arquivos.
    Bon.ExigirConectado;
    Arqs:=ArquivosNfe(DM,Empresa,NFE_CODIGO);
    Envio:=Bon.EnviarDocumento(Numero,Mensagem,Arqs.NomePDF,Arqs.PDF);
    RegistrarEnvio(DM,Req,Envio,'DOCUMENTO',Mensagem,Arqs.NomePDF,'application/pdf');
    Envio:=Bon.EnviarMidia(Numero,'DOCUMENTO','application/xml','',Arqs.NomeXML,Arqs.XML);
    RegistrarEnvio(DM,Req,Envio,'DOCUMENTO','',Arqs.NomeXML,'application/xml');
    if Arqs.Boletos<>'' then
    begin
      Envio:=Bon.EnviarDocumento(Numero,'',Arqs.NomeBoletos,Arqs.Boletos);
      RegistrarEnvio(DM,Req,Envio,'DOCUMENTO','',Arqs.NomeBoletos,'application/pdf');
    end;
    Result:=RetornoOK(TJSONString.Create('NF-e enviada para '+NumeroWhatsApp(Numero)+'.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviarnfe) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

//###### AUXILIARES #######

function EnviarBoletos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op enviarboletos: CLIENTE, CODIGOS (os boletos dele, da selecao de boletos) e NUMERO. GerarZap do FormBoletosSelecionar do Firenet:
//mensagem do PAR_BOLETOSZAPASSUNTO (sem ele, uma mensagem simples) como legenda do PDF BoletosCLI_<cliente>.pdf com todos.
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  Cliente: Integer;
  Codigos: TArray<Integer>;
  Numero, Mensagem, Nome, Arquivo, PDF: String;
begin
  Bon:=nil;
  try
    Cliente:=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
    Codigos:=LerCodigos(Req);
    Numero:=Trim(Req.ContentFields.Field('NUMERO').AsString);
    if Cliente=0 then
    raise Exception.Create('Cliente não informado.');
    if Numero='' then
    raise Exception.Create('Nenhum número WhatsApp (Fone 01) no cadastro do cliente '+Cliente.ToString+'.');
    ConferirSelecao(DM,Codigos,Cliente,'enviar');
    DM.AbrirEmpresaParametros;
    Mensagem:=MensagemSelecao(DM,DM.TBParametrosPAR_BOLETOSZAPASSUNTO.Value,Cliente,Codigos,Nome);
    if Trim(Mensagem)='' then
    Mensagem:='Olá, '+Nome+'!'+#10+'Segue(m) o(s) boleto(s) '+ListaCodigos(Codigos)+'.';
    FormMain.Logar(PrefixLog+'(enviarboletos) cliente '+Cliente.ToString+', boletos '+ListaCodigos(Codigos)+' para '+Numero+' por '+ApelidoUsuario(Req));

    Bon:=TBonAPI.Create(Empresa);
    NumeroWhatsApp(Numero); //confere o numero antes de gerar o PDF.
    Bon.ExigirConectado;
    Arquivo:='BoletosCLI_'+AT(IntToStr(Cliente),'0',6,taRight)+'.pdf';
    PDF:=PDFBoletos(DM,Codigos,'');
    Envio:=Bon.EnviarDocumento(Numero,Mensagem,Arquivo,PDF);
    RegistrarEnvio(DM,Req,Envio,'DOCUMENTO',Mensagem,Arquivo,'application/pdf');
    Result:=RetornoOK(TJSONString.Create('Boleto(s) '+ListaCodigos(Codigos)+' enviado(s) para '+NumeroWhatsApp(Numero)+'.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviarboletos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;
procedure RegistrarEnvio(DM: TDMFirenet; Req: THorseRequest; const Envio: TBonEnvio; const Tipo, Texto, Arquivo, MimeType: String);
//grava no historico do atendimento o que foi enviado pelo Angus, com o usuario e o vendedor dele. Estes envios nao assumem a conversa.
//O erro aqui (ex.: base sem as tabelas ZAP*) so vai para o log: a mensagem ja foi enviada.
var M: TZapMensagem;
begin
  if Envio.Id='' then Exit;
  try
    M:=NovaMensagem;
    M.IdWhats :=Envio.Id;
    M.Jid     :=Envio.Jid;
    M.Direcao :='S';
    M.Tipo    :=Tipo;
    M.Texto   :=Texto;
    M.Arquivo :=Arquivo;
    M.MimeType:=MimeType;
    M.Status  :=StatusEvolution(Envio.Status);
    if M.Status='' then M.Status:='P';
    M.Usuario :=ApelidoUsuario(Req);
    M.Vendedor:=VendedorUsuario(DM,Req);
    M.Assumir :=False;
    if M.Jid<>'' then GravarMensagem(DM,M);
  except on ex:Exception do
    FormMain.Logar(PrefixLog+'(historico) exception: '+ex.Message);
  end;
end;

function ApelidoUsuario(Req: THorseRequest): String;
//so para o log. O GetUserFromToken cria um objeto novo a cada chamada.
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

end.
