//Atualizacoes:
//2026.12.02 - Criada: atendimento pelo WhatsApp da empresa (conversas gravadas pelo Bon.Webhook/WhatsAppConversas): lista das conversas,
//             mensagens, responder (texto e arquivo), midia, assumir, transferir, encerrar e vincular o cliente.
//2026.12.02 - Fase 3: ops cliente (conversas e telefones do cliente) e iniciar (conversa com um numero, conferido na Evolution); enviar
//             e enviararquivo gravam o TELEVENDAS (atendimento de onde a conversa foi aberta).
//2026.12.03 - Foto do perfil: ZAC_FOTO (link do WhatsApp) e ZAC_DTFOTO (quando foi buscada) nas conversas, FOTOATUALIZAR na lista e
//             op fotos (livre), que busca na Evolution so as que faltam ou estao vencendo e grava.
unit Firenet.Atendimento;

//##############################################################################
// Regras: quem assume primeiro fica com a conversa. Responder pelo Angus      //
// assume a conversa que esta na fila (ou encerrada). O usuario vendedor nao   //
// responde, transfere nem encerra a conversa em atendimento por outro         //
// vendedor; quem nao e vendedor (gestor) faz tudo. Todos veem todas.          //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Conversas(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Mensagens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function EnviarArquivo(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Midia(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Assumir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Transferir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Encerrar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Vincular(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ConversasCliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Iniciar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Fotos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

const
  PrefixLog='FIRENET.ATENDIMENTO: ';
  CamposConversa='C.ZAC_CODIGO, C.ZAC_JID, C.ZAC_NUMERO, C.ZAC_NOME, C.ZAC_CLIENTE, CL.CLI_NOME, C.ZAC_VENDEDOR, V.VEN_NOME, C.ZAC_STATUS, '+
                 'C.ZAC_NAOLIDAS, C.ZAC_ULTIMA, C.ZAC_DTULTIMA, C.ZAC_FOTO, C.ZAC_DTFOTO '+
                 'from ZAPCONVERSAS C left join CLIENTES CL on CL.CLI_CODIGO=C.ZAC_CLIENTE left join VENDEDORES V on V.VEN_CODIGO=C.ZAC_VENDEDOR';
  MensagensPorPagina=50;
  TamanhoMaximoArquivo=16*1024*1024; //limite das midias no WhatsApp.
  FotosPorConsulta=10;               //conversas por chamada da op fotos (cada foto vencida e uma chamada a Evolution).

implementation
uses System.Classes, System.StrUtils, System.NetEncoding, System.DateUtils, Data.DB, Acessos, Funcoes, FuncoesFirenet, WhatsAppBon,
     WhatsAppConversas;

function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;
function ApelidoUsuario(Req: THorseRequest): String; forward;
function ConversaJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject; forward;
function ConferirResponsavel(DM: TDMFirenet; Req: THorseRequest; Conversa: Integer): Integer; forward;
function MensagemJSON(DM: TDMFirenet): TJSONObject; forward;
function Digitos(const Texto: String): String; forward;
function FotoVencida(const Foto: String; DtFoto: TField): Boolean; forward;
procedure MarcarFotos(Q: TDataSet; Lista: TJSONArray); forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/atendimento', VerificarOperacao);
  //controle de acessos (Acessos.pas): todas registradas.
  RegistrarFuncao('firenet/atendimento','conversas',    'Atendimento WhatsApp','Ver conversas');
  RegistrarFuncao('firenet/atendimento','mensagens',    'Atendimento WhatsApp','Ver mensagens');
  RegistrarFuncao('firenet/atendimento','midia',        'Atendimento WhatsApp','Ver imagens, áudios e arquivos');
  RegistrarFuncao('firenet/atendimento','enviar',       'Atendimento WhatsApp','Responder');
  RegistrarFuncao('firenet/atendimento','enviararquivo','Atendimento WhatsApp','Enviar arquivos');
  RegistrarFuncao('firenet/atendimento','assumir',      'Atendimento WhatsApp','Assumir conversa');
  RegistrarFuncao('firenet/atendimento','transferir',   'Atendimento WhatsApp','Transferir conversa');
  RegistrarFuncao('firenet/atendimento','encerrar',     'Atendimento WhatsApp','Encerrar conversa');
  RegistrarFuncao('firenet/atendimento','vincular',     'Atendimento WhatsApp','Vincular cliente');
  RegistrarFuncao('firenet/atendimento','cliente',      'Atendimento WhatsApp','Conversas do cliente');
  RegistrarFuncao('firenet/atendimento','iniciar',      'Atendimento WhatsApp','Iniciar conversa');
  //fotos fica livre: so atualiza a foto do perfil das conversas que a lista (conversas) ja mostrou.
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

      if Operacao='conversas'     then Res.Send( Conversas(DM,Req)             ).Status(200) else
      if Operacao='mensagens'     then Res.Send( Mensagens(DM,Req)             ).Status(200) else
      if Operacao='enviar'        then Res.Send( Enviar(DM,Req,Empresa)        ).Status(200) else
      if Operacao='enviararquivo' then Res.Send( EnviarArquivo(DM,Req,Empresa) ).Status(200) else
      if Operacao='midia'         then Res.Send( Midia(DM,Req,Empresa)         ).Status(200) else
      if Operacao='assumir'       then Res.Send( Assumir(DM,Req)               ).Status(200) else
      if Operacao='transferir'    then Res.Send( Transferir(DM,Req)            ).Status(200) else
      if Operacao='encerrar'      then Res.Send( Encerrar(DM,Req)              ).Status(200) else
      if Operacao='vincular'      then Res.Send( Vincular(DM,Req)              ).Status(200) else
      if Operacao='cliente'       then Res.Send( ConversasCliente(DM,Req)      ).Status(200) else
      if Operacao='iniciar'       then Res.Send( Iniciar(DM,Req,Empresa)       ).Status(200) else
      if Operacao='fotos'         then Res.Send( Fotos(DM,Req,Empresa)         ).Status(200) else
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

function Conversas(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FILTRO: FILA (sem responsavel), MINHAS (em atendimento pelo vendedor do usuario), ABERTAS (padrao: fila + em atendimento),
//ENCERRADAS ou TODAS. PESQUISA: parte do nome do contato/cliente ou do numero. Mais recentes primeiro.
//Devolve tambem CONTADORES (FILA, MINHAS e NAOLIDAS = nao lidas da fila e das minhas) e VENDEDOR (o do usuario, 0 = nao e vendedor).
//Cada conversa leva FOTOATUALIZAR (S = sem foto buscada ou link vencendo: o Angus pede pela op fotos).
var
  Pagina, Registros, Skip, Vendedor: Integer;
  Filtro, Pesquisa, Numero, Where: String;
  Retorno, Contadores: TJSONObject;
  Lista: TJSONArray;
begin
  try
    Pagina  :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    if Pagina<1 then Pagina:=1;
    Filtro  :=UpperCase(San(Req.ContentFields.Field('FILTRO').AsString));
    Pesquisa:=UpperCase(Trim(San(Req.ContentFields.Field('PESQUISA').AsString)));
    Vendedor:=VendedorUsuario(DM,Req);

    if Filtro='FILA'       then Where:=' and C.ZAC_STATUS=''A''' else
    if Filtro='MINHAS'     then Where:=' and C.ZAC_STATUS=''E'' and C.ZAC_VENDEDOR='+Vendedor.ToString else
    if Filtro='ENCERRADAS' then Where:=' and C.ZAC_STATUS=''F''' else
    if Filtro='TODAS'      then Where:='' else
    Where:=' and C.ZAC_STATUS in (''A'',''E'')';
    Numero:=Digitos(Pesquisa);
    if Pesquisa<>'' then
    begin
      if Length(Numero)>=4 then
      Where:=Where+' and (C.ZAC_NUMERO containing :numero or upper(C.ZAC_NOME) containing :pesquisa or upper(CL.CLI_NOME) containing :pesquisa)' else
      Where:=Where+' and (upper(C.ZAC_NOME) containing :pesquisa or upper(CL.CLI_NOME) containing :pesquisa)';
    end;

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select first('+Registros.ToString+') skip('+Skip.ToString+') '+CamposConversa+' where 1=1 '+Where+
                        ' order by C.ZAC_DTULTIMA desc nulls last, C.ZAC_CODIGO desc';
    if Pesquisa<>'' then
    begin
      DM.Query1.ParamByName('pesquisa').AsString:=Pesquisa;
      if Length(Numero)>=4 then DM.Query1.ParamByName('numero').AsString:=Numero;
    end;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Lista:=DM.Query1.ToJSONArray;
    Retorno.AddPair('msg',Lista);
    MarcarFotos(DM.Query1,Lista);
    DM.Query1.Close;

    DM.Query2.Close;
    DM.Query2.SQL.Text:='select sum(iif(ZAC_STATUS=''A'',1,0)) as FILA, '+
                        'sum(iif(ZAC_STATUS=''E'' and ZAC_VENDEDOR=:v,1,0)) as MINHAS, '+
                        'sum(iif(ZAC_STATUS=''A'' or (ZAC_STATUS=''E'' and ZAC_VENDEDOR=:v),coalesce(ZAC_NAOLIDAS,0),0)) as NAOLIDAS '+
                        'from ZAPCONVERSAS where ZAC_STATUS in (''A'',''E'')';
    DM.Query2.ParamByName('v').AsInteger:=Vendedor;
    DM.Query2.Open;
    Contadores:=TJSONObject.Create;
    Contadores.AddPair('FILA',TJSONNumber.Create(DM.Query2.FieldByName('FILA').AsInteger));
    Contadores.AddPair('MINHAS',TJSONNumber.Create(DM.Query2.FieldByName('MINHAS').AsInteger));
    Contadores.AddPair('NAOLIDAS',TJSONNumber.Create(DM.Query2.FieldByName('NAOLIDAS').AsInteger));
    DM.Query2.Close;
    Retorno.AddPair('CONTADORES',Contadores);
    Retorno.AddPair('VENDEDOR',TJSONNumber.Create(Vendedor));
    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(conversas) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Mensagens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ZAC_CODIGO e: DEPOIS (so as mensagens depois desse ZAM_CODIGO, para a consulta periodica, com o STATUS das ultimas enviadas) ou
//ANTES (a pagina anterior a esse ZAM_CODIGO); sem os dois, as ultimas. LER=S zera as nao lidas.
//Devolve MENSAGENS (em ordem), STATUS, CONVERSA (situacao atual) e MAIS (S = ha mensagens mais antigas).
var
  Conversa, Depois, Antes, i: Integer;
  Lista, Status: TJSONArray;
  Item: TJSONObject;
  Dados: TJSONObject;
  Mais: Boolean;
  Itens: array of TJSONObject;
begin
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    Depois  :=SoNumeros(Req.ContentFields.Field('DEPOIS').AsString);
    Antes   :=SoNumeros(Req.ContentFields.Field('ANTES').AsString);
    if Conversa=0 then raise Exception.Create('Conversa não informada.');

    if San(Req.ContentFields.Field('LER').AsString)='S' then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_NAOLIDAS=0 where ZAC_CODIGO=:c and coalesce(ZAC_NAOLIDAS,0)<>0';
      DM.Query1.ParamByName('c').AsInteger:=Conversa;
      DM.Query1.ExecSQL;
    end;

    Dados:=TJSONObject.Create;
    try
      Dados.AddPair('CONVERSA',ConversaJSON(DM,Conversa));

      Lista:=TJSONArray.Create;
      Dados.AddPair('MENSAGENS',Lista);
      DM.Query1.Close;
      if Depois>0 then
      DM.Query1.SQL.Text:='select M.*, V.VEN_NOME from ZAPMENSAGENS M left join VENDEDORES V on V.VEN_CODIGO=M.ZAM_VENDEDOR '+
                          'where M.ZAM_CONVERSA=:c and M.ZAM_CODIGO>:d order by M.ZAM_CODIGO' else
      DM.Query1.SQL.Text:='select first '+(MensagensPorPagina+1).ToString+' M.*, V.VEN_NOME from ZAPMENSAGENS M '+
                          'left join VENDEDORES V on V.VEN_CODIGO=M.ZAM_VENDEDOR where M.ZAM_CONVERSA=:c'+
                          IfThen(Antes>0,' and M.ZAM_CODIGO<:a','')+' order by M.ZAM_CODIGO desc';
      DM.Query1.ParamByName('c').AsInteger:=Conversa;
      if Depois>0 then DM.Query1.ParamByName('d').AsInteger:=Depois else
      if Antes>0 then DM.Query1.ParamByName('a').AsInteger:=Antes;
      DM.Query1.Open;

      Mais:=False;
      if Depois>0 then
      begin
        while not DM.Query1.Eof do
        begin
          Lista.AddElement(MensagemJSON(DM));
          DM.Query1.Next;
        end;
      end else
      begin
        //veio do mais novo para o mais antigo: devolve em ordem. A linha a mais so diz se ha pagina anterior.
        SetLength(Itens,0);
        while not DM.Query1.Eof do
        begin
          if Length(Itens)=MensagensPorPagina then
          begin
            Mais:=True;
            Break;
          end;
          Itens:=Itens+[MensagemJSON(DM)];
          DM.Query1.Next;
        end;
        for i:=High(Itens) downto 0 do Lista.AddElement(Itens[i]);
      end;
      DM.Query1.Close;
      Dados.AddPair('MAIS',IfThen(Mais,'S','N'));

      //status das ultimas enviadas (entregue/lida chegam depois).
      Status:=TJSONArray.Create;
      Dados.AddPair('STATUS',Status);
      if Depois>0 then
      begin
        DM.Query1.SQL.Text:='select first 30 ZAM_CODIGO, ZAM_STATUS from ZAPMENSAGENS where ZAM_CONVERSA=:c and ZAM_DIRECAO=''S'' '+
                            'order by ZAM_CODIGO desc';
        DM.Query1.ParamByName('c').AsInteger:=Conversa;
        DM.Query1.Open;
        while not DM.Query1.Eof do
        begin
          Item:=TJSONObject.Create;
          Item.AddPair('ZAM_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('ZAM_CODIGO').AsInteger));
          Item.AddPair('ZAM_STATUS',DM.Query1.FieldByName('ZAM_STATUS').AsString);
          Status.AddElement(Item);
          DM.Query1.Next;
        end;
        DM.Query1.Close;
      end;
    except
      Dados.Free;
      raise;
    end;
    Result:=RetornoOK(Dados);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(mensagens) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function DestinoConversa(DM: TDMFirenet; Conversa: Integer; out Jid: String): String;
//numero (ou o jid, no contato @lid) para o envio pela Evolution.
begin
  DM.Query2.Close;
  DM.Query2.SQL.Text:='select ZAC_JID, ZAC_NUMERO from ZAPCONVERSAS where ZAC_CODIGO=:c';
  DM.Query2.ParamByName('c').AsInteger:=Conversa;
  DM.Query2.Open;
  if DM.Query2.IsEmpty then raise Exception.Create('Conversa não encontrada.');
  Jid:=DM.Query2.FieldByName('ZAC_JID').AsString;
  Result:=DM.Query2.FieldByName('ZAC_NUMERO').AsString;
  if Result='' then Result:=Jid;
  DM.Query2.Close;
end;

procedure GravarEnvio(DM: TDMFirenet; Req: THorseRequest; const Envio: TBonEnvio; const Jid: String; Vendedor: Integer;
  const Tipo, Texto, Arquivo, MimeType: String);
//grava a mensagem enviada na conversa (pelo jid dela) e assume a conversa, se estiver sem responsavel. TELEVENDAS: o atendimento
//do televendas de onde a conversa foi aberta.
var M: TZapMensagem;
begin
  if Envio.Id='' then Exit;
  M:=NovaMensagem;
  M.Televendas:=SoNumeros(Req.ContentFields.Field('TELEVENDAS').AsString);
  M.IdWhats :=Envio.Id;
  M.Jid     :=Jid;
  M.Direcao :='S';
  M.Tipo    :=Tipo;
  M.Texto   :=Texto;
  M.Arquivo :=Arquivo;
  M.MimeType:=MimeType;
  M.Status  :=StatusEvolution(Envio.Status);
  if M.Status='' then M.Status:='P';
  M.Usuario :=ApelidoUsuario(Req);
  M.Vendedor:=Vendedor;
  M.Assumir :=True;
  GravarMensagem(DM,M);
end;

function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//ZAC_CODIGO e MENSAGEM.
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  Conversa, Vendedor: Integer;
  Mensagem, Destino, Jid: String;
begin
  Bon:=nil;
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    Mensagem:=Req.ContentFields.Field('MENSAGEM').AsString;
    if Conversa=0 then raise Exception.Create('Conversa não informada.');
    if Trim(Mensagem)='' then raise Exception.Create('Informe a mensagem.');
    Vendedor:=ConferirResponsavel(DM,Req,Conversa);
    Destino:=DestinoConversa(DM,Conversa,Jid);

    Bon:=TBonAPI.Create(Empresa);
    Envio:=Bon.EnviarTexto(Destino,Mensagem);
    GravarEnvio(DM,Req,Envio,Jid,Vendedor,'TEXTO',Mensagem,'','');
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function EnviarArquivo(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//ZAC_CODIGO, MENSAGEM (legenda) e o arquivo (um so, ate 16 MB). Imagem e video vao como midia; o resto, como documento.
var
  Bon: TBonAPI;
  Envio: TBonEnvio;
  Conversa, Vendedor: Integer;
  Mensagem, Destino, Jid, Nome, Mime, Tipo: String;
  Dados: TBytesStream;
begin
  Bon:=nil;
  Dados:=nil;
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    Mensagem:=Req.ContentFields.Field('MENSAGEM').AsString;
    if Conversa=0 then raise Exception.Create('Conversa não informada.');
    if Req.RawWebRequest.Files.Count=0 then raise Exception.Create('Escolha o arquivo.');
    Nome:=ExtractFileName(Req.RawWebRequest.Files[0].FileName);
    Mime:=LowerCase(Req.RawWebRequest.Files[0].ContentType);
    if Mime='' then Mime:='application/octet-stream';
    Dados:=TBytesStream.Create;
    Dados.CopyFrom(Req.RawWebRequest.Files[0].Stream,0);
    if Dados.Size=0 then raise Exception.Create('Arquivo vazio.');
    if Dados.Size>TamanhoMaximoArquivo then raise Exception.Create('O arquivo passa de 16 MB.');
    if Mime.StartsWith('image/') and (Mime<>'image/svg+xml') then Tipo:='IMAGEM' else
    if Mime.StartsWith('video/') then Tipo:='VIDEO' else
    Tipo:='DOCUMENTO';

    Vendedor:=ConferirResponsavel(DM,Req,Conversa);
    Destino:=DestinoConversa(DM,Conversa,Jid);
    FormMain.Logar(PrefixLog+'(enviararquivo) '+Nome+' na conversa '+Conversa.ToString+' por '+ApelidoUsuario(Req));

    Bon:=TBonAPI.Create(Empresa);
    Envio:=Bon.EnviarMidia(Destino,Tipo,Mime,Mensagem,Nome,TNetEncoding.Base64.EncodeBytesToString(Copy(Dados.Bytes,0,Dados.Size)));
    GravarEnvio(DM,Req,Envio,Jid,Vendedor,Tipo,Mensagem,Nome,Mime);
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviararquivo) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Dados);
  FreeAndNil(Bon);
end;

function Midia(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//ZAM_CODIGO: a imagem, o audio, o video ou o documento da mensagem, buscado na Evolution. Devolve BASE64, MIMETYPE e ARQUIVO.
var
  Bon: TBonAPI;
  Codigo: Integer;
  Id, Mime, Arquivo, Base64: String;
  Dados: TJSONObject;
begin
  Bon:=nil;
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('ZAM_CODIGO').AsString);
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select ZAM_IDWHATS, ZAM_MIMETYPE, ZAM_ARQUIVO from ZAPMENSAGENS where ZAM_CODIGO=:c';
    DM.Query1.ParamByName('c').AsInteger:=Codigo;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then raise Exception.Create('Mensagem não encontrada.');
    Id:=DM.Query1.FieldByName('ZAM_IDWHATS').AsString;
    Mime:=DM.Query1.FieldByName('ZAM_MIMETYPE').AsString;
    Arquivo:=DM.Query1.FieldByName('ZAM_ARQUIVO').AsString;
    DM.Query1.Close;

    Bon:=TBonAPI.Create(Empresa);
    Base64:=Bon.BaixarMidia(Id,Mime);
    Dados:=TJSONObject.Create;
    Dados.AddPair('BASE64',Base64);
    Dados.AddPair('MIMETYPE',Mime);
    Dados.AddPair('ARQUIVO',Arquivo);
    Result:=RetornoOK(Dados);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(midia) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function Assumir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ZAC_CODIGO: o vendedor do usuario fica com a conversa, se ela estiver na fila, encerrada ou ja for dele.
var
  Conversa, Vendedor: Integer;
  Nome: String;
begin
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    Vendedor:=VendedorUsuario(DM,Req);
    if Vendedor=0 then
    raise Exception.Create('Seu usuário não está ligado a um vendedor nesta empresa. Peça ao administrador para informar o vendedor em Empresas do Usuário.');

    DM.Query1.Close;
    DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_VENDEDOR=:v, ZAC_STATUS=''E'', ZAC_USUARIO=:u, ZAC_DTATUALIZACAO=current_date '+
                        'where ZAC_CODIGO=:c and (ZAC_VENDEDOR is null or ZAC_STATUS<>''E'' or ZAC_VENDEDOR=:v)';
    DM.Query1.ParamByName('v').AsInteger:=Vendedor;
    DM.Query1.ParamByName('u').AsString:=Copy(ApelidoUsuario(Req),1,20);
    DM.Query1.ParamByName('c').AsInteger:=Conversa;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    begin
      DM.Query1.SQL.Text:='select V.VEN_NOME from ZAPCONVERSAS C left join VENDEDORES V on V.VEN_CODIGO=C.ZAC_VENDEDOR where C.ZAC_CODIGO=:c';
      DM.Query1.ParamByName('c').AsInteger:=Conversa;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then raise Exception.Create('Conversa não encontrada.');
      Nome:=DM.Query1.FieldByName('VEN_NOME').AsString;
      DM.Query1.Close;
      raise Exception.Create('Esta conversa já está em atendimento por '+Nome+'.');
    end;
    FormMain.Logar(PrefixLog+'(assumir) conversa '+Conversa.ToString+' pelo vendedor '+Vendedor.ToString);
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Transferir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ZAC_CODIGO e VENDEDOR (0 = devolve para a fila).
var Conversa, Vendedor: Integer;
begin
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    Vendedor:=SoNumeros(Req.ContentFields.Field('VENDEDOR').AsString);
    ConferirResponsavel(DM,Req,Conversa);
    if Vendedor>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select VEN_STATUS from VENDEDORES where VEN_CODIGO=:v';
      DM.Query1.ParamByName('v').AsInteger:=Vendedor;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then raise Exception.Create('Vendedor não encontrado.');
      if DM.Query1.FieldByName('VEN_STATUS').AsString='I' then raise Exception.Create('Vendedor inativo.');
      DM.Query1.Close;
    end;

    DM.Query1.Close;
    if Vendedor>0 then
    DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_VENDEDOR=:v, ZAC_STATUS=''E'', ZAC_USUARIO=:u, ZAC_DTATUALIZACAO=current_date where ZAC_CODIGO=:c' else
    DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_VENDEDOR=null, ZAC_STATUS=''A'', ZAC_USUARIO=:u, ZAC_DTATUALIZACAO=current_date where ZAC_CODIGO=:c';
    if Vendedor>0 then DM.Query1.ParamByName('v').AsInteger:=Vendedor;
    DM.Query1.ParamByName('u').AsString:=Copy(ApelidoUsuario(Req),1,20);
    DM.Query1.ParamByName('c').AsInteger:=Conversa;
    DM.Query1.ExecSQL;
    FormMain.Logar(PrefixLog+'(transferir) conversa '+Conversa.ToString+' para o vendedor '+Vendedor.ToString);
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Encerrar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ZAC_CODIGO. Se o contato mandar mensagem depois, a conversa volta para a fila.
var Conversa: Integer;
begin
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    ConferirResponsavel(DM,Req,Conversa);
    DM.Query1.Close;
    DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_STATUS=''F'', ZAC_NAOLIDAS=0, ZAC_USUARIO=:u, ZAC_DTATUALIZACAO=current_date where ZAC_CODIGO=:c';
    DM.Query1.ParamByName('u').AsString:=Copy(ApelidoUsuario(Req),1,20);
    DM.Query1.ParamByName('c').AsInteger:=Conversa;
    DM.Query1.ExecSQL;
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Vincular(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ZAC_CODIGO e CLIENTE (0 = tira o vinculo).
var Conversa, Cliente: Integer;
begin
  try
    Conversa:=SoNumeros(Req.ContentFields.Field('ZAC_CODIGO').AsString);
    Cliente :=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
    if Cliente>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select CLI_CODIGO from CLIENTES where CLI_CODIGO=:c';
      DM.Query1.ParamByName('c').AsInteger:=Cliente;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then raise Exception.Create('Cliente não encontrado.');
      DM.Query1.Close;
    end;
    DM.Query1.Close;
    if Cliente>0 then
    DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_CLIENTE=:cliente, ZAC_USUARIO=:u, ZAC_DTATUALIZACAO=current_date where ZAC_CODIGO=:c' else
    DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_CLIENTE=null, ZAC_USUARIO=:u, ZAC_DTATUALIZACAO=current_date where ZAC_CODIGO=:c';
    if Cliente>0 then DM.Query1.ParamByName('cliente').AsInteger:=Cliente;
    DM.Query1.ParamByName('u').AsString:=Copy(ApelidoUsuario(Req),1,20);
    DM.Query1.ParamByName('c').AsInteger:=Conversa;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then raise Exception.Create('Conversa não encontrada.');
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function ConversasCliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//CLIENTE: nome, telefones (CLI_FONE1..3 preenchidos) e as conversas ligadas a ele (mais recentes primeiro), para abrir a partir do
//cadastro do cliente e do televendas.
var
  Cliente, i: Integer;
  Dados: TJSONObject;
  Fones: TJSONArray;
  Fone: String;
begin
  try
    Cliente:=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
    if Cliente=0 then raise Exception.Create('Cliente não informado.');
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select CLI_CODIGO, CLI_NOME, CLI_FONE1, CLI_FONE2, CLI_FONE3 from CLIENTES where CLI_CODIGO=:c';
    DM.Query1.ParamByName('c').AsInteger:=Cliente;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then raise Exception.Create('Cliente não encontrado.');

    Dados:=TJSONObject.Create;
    try
      Dados.AddPair('CLI_CODIGO',TJSONNumber.Create(Cliente));
      Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
      Fones:=TJSONArray.Create;
      Dados.AddPair('FONES',Fones);
      for i:=1 to 3 do
      begin
        Fone:=Trim(DM.Query1.FieldByName('CLI_FONE'+i.ToString).AsString);
        if Fone<>'' then Fones.Add(Fone);
      end;
      DM.Query1.Close;

      DM.Query1.SQL.Text:='select '+CamposConversa+' where C.ZAC_CLIENTE=:c order by C.ZAC_DTULTIMA desc nulls last, C.ZAC_CODIGO desc';
      DM.Query1.ParamByName('c').AsInteger:=Cliente;
      DM.Query1.Open;
      Dados.AddPair('CONVERSAS',DM.Query1.ToJSONArray);
      DM.Query1.Close;
    except
      Dados.Free;
      raise;
    end;
    Result:=RetornoOK(Dados);

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Iniciar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//NUMERO (com DDD) e CLIENTE (opcional): confere na Evolution se o numero tem WhatsApp (ela devolve o jid certo, com ou sem o nono
//digito) e abre a conversa dele, criando na fila se ainda nao existir. Devolve a conversa.
var
  Bon: TBonAPI;
  Numero, Jid: String;
  Cliente, Conversa: Integer;
begin
  Bon:=nil;
  try
    Numero :=Trim(Req.ContentFields.Field('NUMERO').AsString);
    Cliente:=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
    Numero :=NumeroWhatsApp(Numero);

    Bon:=TBonAPI.Create(Empresa);
    Jid:=Bon.ConsultarNumero(Numero);
    if Jid='' then raise Exception.Create('O número '+Numero+' não tem WhatsApp.');

    Conversa:=AbrirConversa(DM,Jid,Cliente,Copy(ApelidoUsuario(Req),1,20));
    FormMain.Logar(PrefixLog+'(iniciar) conversa '+Conversa.ToString+' com '+Numero+' por '+ApelidoUsuario(Req));
    Result:=RetornoOK(ConversaJSON(DM,Conversa));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(iniciar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Bon);
end;

function Fotos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//CODIGOS: ZAC_CODIGO separados por virgula (ate FotosPorConsulta). Busca na Evolution a foto do perfil das conversas sem foto
//buscada ou com o link vencendo (FotoVencida) e grava ZAC_FOTO/ZAC_DTFOTO; as outras voltam com o que ja esta gravado.
//Devolve [{ZAC_CODIGO, ZAC_FOTO}]. Se a Evolution falhar (WhatsApp desconectado), para ali e devolve as que ja conferiu.
var
  Bon: TBonAPI;
  Lista: TJSONArray;
  Item: TJSONObject;
  Codigos: TArray<String>;
  i, Codigo, Total: Integer;
  Jid, Foto: String;
  Vencida, Falhou: Boolean;
begin
  Bon:=nil;
  Lista:=TJSONArray.Create;
  try
    //sem o San: ele tiraria as virgulas.
    Codigos:=Req.ContentFields.Field('CODIGOS').AsString.Split([',']);
    Total:=0;
    Falhou:=False;
    for i:=0 to High(Codigos) do
    begin
      if Falhou or (Total>=FotosPorConsulta) then Break;
      Codigo:=SoNumeros(Codigos[i]);
      if Codigo<=0 then Continue;
      Inc(Total);

      DM.Query1.Close;
      DM.Query1.SQL.Text:='select ZAC_JID, ZAC_FOTO, ZAC_DTFOTO from ZAPCONVERSAS where ZAC_CODIGO=:c';
      DM.Query1.ParamByName('c').AsInteger:=Codigo;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then Continue;
      Jid    :=DM.Query1.FieldByName('ZAC_JID').AsString;
      Foto   :=DM.Query1.FieldByName('ZAC_FOTO').AsString;
      Vencida:=FotoVencida(Foto,DM.Query1.FieldByName('ZAC_DTFOTO'));
      DM.Query1.Close;

      if Vencida and (Jid<>'') then
      begin
        try
          if not Assigned(Bon) then Bon:=TBonAPI.Create(Empresa);
          Foto:=Bon.FotoPerfil(Jid);
        except on ex:Exception do
          begin
            FormMain.Logar(PrefixLog+'(fotos) conversa '+Codigo.ToString+': '+ex.Message);
            Falhou:=True;
            Continue;
          end;
        end;
        if Length(Foto)>1000 then Foto:=''; //nao cabe no ZAC_FOTO (DN_TEXTOLONGO).
        DM.Query1.SQL.Text:='update ZAPCONVERSAS set ZAC_FOTO=:f, ZAC_DTFOTO=current_timestamp where ZAC_CODIGO=:c';
        DM.Query1.ParamByName('f').AsString:=Foto;
        DM.Query1.ParamByName('c').AsInteger:=Codigo;
        DM.Query1.ExecSQL;
      end;

      Item:=TJSONObject.Create;
      Item.AddPair('ZAC_CODIGO',TJSONNumber.Create(Codigo));
      Item.AddPair('ZAC_FOTO',Foto);
      Lista.AddElement(Item);
    end;
    Result:=RetornoOK(Lista);
    Lista:=nil;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(fotos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Lista);
  FreeAndNil(Bon);
end;

//###### AUXILIARES #######

function ExpiracaoFoto(const URL: String): TDateTime;
//validade do link da foto: o parametro oe (segundos desde 1970, em hexadecimal). 0 = o link nao tem.
var
  P, F: Integer;
  Hexa: String;
  Valor: Int64;
begin
  Result:=0;
  P:=Pos('&oe=',URL);
  if P=0 then P:=Pos('?oe=',URL);
  if P=0 then Exit;
  P:=P+4;
  F:=P;
  while (F<=Length(URL)) and CharInSet(URL[F],['0'..'9','a'..'f','A'..'F']) do Inc(F);
  Hexa:=Copy(URL,P,F-P);
  if (Hexa<>'') and (Length(Hexa)<=12) and TryStrToInt64('$'+Hexa,Valor) and (Valor>0) then
  Result:=UnixToDateTime(Valor,False);
end;

function FotoVencida(const Foto: String; DtFoto: TField): Boolean;
//S = buscar a foto de novo: nunca buscada, buscada ha mais de 7 dias (o contato pode ter trocado), sem foto ha mais de 1 dia, ou
//link que vence em menos de 1 dia (pelo oe; sem ele, 1 dia depois de buscado). Nunca antes de 1 hora da ultima busca.
var
  Idade, Expira: TDateTime;
begin
  if DtFoto.IsNull then Exit(True);
  Idade:=Now-DtFoto.AsDateTime;
  if Idade<1/24 then Exit(False);
  if Idade>7 then Exit(True);
  if Foto='' then Exit(Idade>1);
  Expira:=ExpiracaoFoto(Foto);
  if Expira>0 then
  Result:=Now>Expira-1 else
  Result:=Idade>1;
end;

procedure MarcarFotos(Q: TDataSet; Lista: TJSONArray);
//FOTOATUALIZAR em cada conversa da lista (mesma ordem do dataset, que ja foi todo lido pelo FetchAll).
var i: Integer;
begin
  i:=0;
  Q.First;
  while not Q.Eof and (i<Lista.Count) do
  begin
    if Lista.Items[i] is TJSONObject then
    TJSONObject(Lista.Items[i]).AddPair('FOTOATUALIZAR',IfThen(FotoVencida(Q.FieldByName('ZAC_FOTO').AsString,Q.FieldByName('ZAC_DTFOTO')),'S','N'));
    Inc(i);
    Q.Next;
  end;
end;

function ConferirResponsavel(DM: TDMFirenet; Req: THorseRequest; Conversa: Integer): Integer;
//vendedor do usuario (0 = nao e vendedor). O usuario vendedor nao mexe na conversa em atendimento por outro vendedor.
begin
  Result:=VendedorUsuario(DM,Req);
  DM.Query2.Close;
  DM.Query2.SQL.Text:='select C.ZAC_STATUS, C.ZAC_VENDEDOR, V.VEN_NOME from ZAPCONVERSAS C left join VENDEDORES V on V.VEN_CODIGO=C.ZAC_VENDEDOR '+
                      'where C.ZAC_CODIGO=:c';
  DM.Query2.ParamByName('c').AsInteger:=Conversa;
  DM.Query2.Open;
  if DM.Query2.IsEmpty then raise Exception.Create('Conversa não encontrada.');
  if (Result<>0) and (DM.Query2.FieldByName('ZAC_STATUS').AsString='E') and not DM.Query2.FieldByName('ZAC_VENDEDOR').IsNull and
     (DM.Query2.FieldByName('ZAC_VENDEDOR').AsInteger<>Result) then
  raise Exception.Create('Esta conversa está em atendimento por '+DM.Query2.FieldByName('VEN_NOME').AsString+'. Peça a transferência.');
  DM.Query2.Close;
end;

function ConversaJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
begin
  DM.Query2.Close;
  DM.Query2.SQL.Text:='select '+CamposConversa+' where C.ZAC_CODIGO=:c';
  DM.Query2.ParamByName('c').AsInteger:=Codigo;
  DM.Query2.Open;
  if DM.Query2.IsEmpty then raise Exception.Create('Conversa não encontrada.');
  Result:=DM.Query2.ToJSONObject;
  DM.Query2.Close;
end;

function MensagemJSON(DM: TDMFirenet): TJSONObject;
//linha atual do DM.Query1. O texto esta em UTF-8 no blob.
var Q: TDataSet;
begin
  Q:=DM.Query1;
  Result:=TJSONObject.Create;
  Result.AddPair('ZAM_CODIGO',TJSONNumber.Create(Q.FieldByName('ZAM_CODIGO').AsInteger));
  Result.AddPair('ZAM_DIRECAO',Q.FieldByName('ZAM_DIRECAO').AsString);
  Result.AddPair('ZAM_TIPO',Q.FieldByName('ZAM_TIPO').AsString);
  if Q.FieldByName('ZAM_TEXTO').IsNull then
  Result.AddPair('ZAM_TEXTO','') else
  Result.AddPair('ZAM_TEXTO',TEncoding.UTF8.GetString(Q.FieldByName('ZAM_TEXTO').AsBytes));
  Result.AddPair('ZAM_ARQUIVO',Q.FieldByName('ZAM_ARQUIVO').AsString);
  Result.AddPair('ZAM_MIMETYPE',Q.FieldByName('ZAM_MIMETYPE').AsString);
  Result.AddPair('ZAM_STATUS',Q.FieldByName('ZAM_STATUS').AsString);
  if Q.FieldByName('ZAM_DATAHORA').IsNull then
  Result.AddPair('ZAM_DATAHORA','') else
  Result.AddPair('ZAM_DATAHORA',FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss',Q.FieldByName('ZAM_DATAHORA').AsDateTime));
  Result.AddPair('ZAM_USUARIO',Q.FieldByName('ZAM_USUARIO').AsString);
  Result.AddPair('ZAM_TELEVENDAS',TJSONNumber.Create(Q.FieldByName('ZAM_TELEVENDAS').AsInteger));
  Result.AddPair('VEN_NOME',Q.FieldByName('VEN_NOME').AsString);
end;

function Digitos(const Texto: String): String;
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(Texto) do
    if CharInSet(Texto[i],['0'..'9']) then Result:=Result+Texto[i];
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
