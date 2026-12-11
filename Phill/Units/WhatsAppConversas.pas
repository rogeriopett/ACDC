//Atualizacoes:
//2026.12.02 - Criada: historico das conversas do WhatsApp da empresa (ZAPCONVERSAS/ZAPMENSAGENS), gravado pelo webhook do Bon
//             (Bon.Webhook) e pelos envios do Angus (Firenet.WhatsApp). Base da tela de atendimento.
//2026.12.02 - GravarMensagem procura a mensagem antes da conversa: a repetida fica na conversa da primeira, mesmo com jid diferente.
//2026.12.02 - ZAM_TELEVENDAS (mensagem enviada a partir de um atendimento do televendas) e AbrirConversa (comecar com um numero).
unit WhatsAppConversas;

//##############################################################################
// ZAPCONVERSAS: uma por contato (ZAC_JID). ZAC_STATUS: A aberta (na fila,    //
// sem responsavel), E em atendimento (ZAC_VENDEDOR), F encerrada.            //
// Quem assume primeiro fica com a conversa. Mensagem do contato numa         //
// conversa encerrada devolve a conversa para a fila (sem vendedor).          //
// O cliente (ZAC_CLIENTE) e procurado pelo numero nos CLI_FONE1..3 so ao     //
// criar a conversa, com e sem o nono digito.                                 //
// ZAPMENSAGENS: ZAM_IDWHATS e o key.id do WhatsApp (unico). ZAM_DIRECAO:     //
// E (do contato) ou S (da empresa, pelo Angus ou pelo celular). ZAM_STATUS:  //
// P pendente, E enviada, R entregue (na entrada: recebida), L lida, X erro.  //
// ZAM_TEXTO: blob com o texto em UTF-8, porque a base e WIN1252 e nao guarda //
// emoji. A midia nao e gravada: fica na Evolution, que devolve o arquivo     //
// pelo ZAM_IDWHATS.                                                          //
//##############################################################################

interface

uses System.SysUtils, System.JSON, DataModFirenet;

type
  TZapMensagem = record
    IdWhats: String;
    Jid: String;        //remoteJid: telefone@s.whatsapp.net (ou @lid, quando o WhatsApp nao informa o telefone).
    Nome: String;       //pushName do contato (so na entrada).
    Direcao: String;    //E ou S.
    Tipo: String;       //TEXTO, IMAGEM, AUDIO, VIDEO, DOCUMENTO, FIGURINHA, LOCALIZACAO, CONTATO ou OUTRO.
    Texto: String;
    Arquivo: String;
    MimeType: String;
    Status: String;
    DataHora: TDateTime;
    Usuario: String;    //apelido de quem enviou pelo Angus.
    Vendedor: Integer;  //vendedor de quem enviou pelo Angus (0 = nenhum).
    Assumir: Boolean;   //o envio pelo Angus assume a conversa que estiver sem responsavel.
    Televendas: Integer;//atendimento do televendas de onde a mensagem foi enviada (0 = nenhum).
  end;

function NovaMensagem: TZapMensagem;
function AbrirConversa(DM: TDMFirenet; const Jid: String; Cliente: Integer; const Usuario: String): Integer;
function GravarMensagem(DM: TDMFirenet; const M: TZapMensagem): Integer;
procedure AtualizarStatusMensagem(DM: TDMFirenet; const IdWhats, Status: String);
function MensagemDoWebhook(Dados: TJSONValue; out M: TZapMensagem): Boolean;
function StatusEvolution(const Status: String): String;
function NumeroDoJid(const Jid: String): String;
function TextoWin1252(const Texto: String; Tamanho: Integer): String;
function ValorJSON(V: TJSONValue; const Caminho: String): String;

implementation
uses System.StrUtils, System.DateUtils, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param, FireDAC.Stan.Error;

//###### AUXILIARES #######

function ValorJSON(V: TJSONValue; const Caminho: String): String;
//valor simples do caminho (ex.: key.id); vazio se nao existir, se for null ou se for objeto/array.
var X: TJSONValue;
begin
  Result:='';
  if V=nil then Exit;
  if Caminho='' then X:=V else X:=V.FindValue(Caminho);
  if (X=nil) or (X is TJSONNull) or (X is TJSONObject) or (X is TJSONArray) then Exit;
  Result:=X.Value;
end;

function TextoWin1252(const Texto: String; Tamanho: Integer): String;
//para as colunas varchar (base WIN1252): sem emoji e sem quebra de linha, cortado no tamanho.
var
  i: Integer;
  C: Char;
  Limpo: String;
  Enc: TEncoding;
begin
  Limpo:='';
  for i:=1 to Length(Texto) do
  begin
    C:=Texto[i];
    if (Ord(C)>=$D800) and (Ord(C)<=$DFFF) then Continue;  //emoji (par substituto)
    if (Ord(C)=$200D) or (Ord(C)=$FE0F) or (Ord(C)=$FE0E) then Continue; //juncao/variacao dos emojis
    if CharInSet(C,[#13,#10,#9]) then C:=' ';
    Limpo:=Limpo+C;
  end;
  Enc:=TEncoding.GetEncoding(1252);
  try
    Limpo:=Enc.GetString(Enc.GetBytes(Limpo)); //o que nao existir no WIN1252 vira '?'
  finally
    Enc.Free;
  end;
  Limpo:=Trim(Limpo);
  while Pos('  ',Limpo)>0 do Limpo:=Limpo.Replace('  ',' ');
  Result:=Copy(Limpo,1,Tamanho);
end;

function NumeroDoJid(const Jid: String): String;
//telefone (55 + DDD + numero) do jid; vazio no @lid, que nao tem o telefone.
begin
  Result:='';
  if EndsText('@s.whatsapp.net',Jid) or EndsText('@c.us',Jid) then
  Result:=Copy(Jid,1,Pos('@',Jid)-1);
end;

function ChaveFone(const Fone: String): String;
//DDD + 8 ultimos digitos (sem o nono digito), para comparar telefones gravados de jeitos diferentes. Sem DDD: so os 8 digitos.
var
  i: Integer;
  D, DDD, R: String;
begin
  Result:='';
  D:='';
  for i:=1 to Length(Fone) do
    if CharInSet(Fone[i],['0'..'9']) then D:=D+Fone[i];
  while D.StartsWith('0') do Delete(D,1,1);
  if ((Length(D)=12) or (Length(D)=13)) and D.StartsWith('55') then Delete(D,1,2);
  case Length(D) of
    10,11: begin DDD:=Copy(D,1,2); R:=Copy(D,3,MaxInt); end;
    8,9:   begin DDD:=''; R:=D; end;
  else
    Exit;
  end;
  if (Length(R)=9) and (R[1]='9') then Delete(R,1,1);
  if Length(R)<>8 then Exit;
  Result:=DDD+R;
end;

function MesmoFone(const A, B: String): Boolean;
begin
  if (A='') or (B='') then Exit(False);
  if (Length(A)=10) and (Length(B)=10) then Result:=(A=B) else
  Result:=(RightStr(A,8)=RightStr(B,8));
end;

function NovaQuery(DM: TDMFirenet): TFDQuery;
begin
  Result:=TFDQuery.Create(nil);
  Result.Connection:=DM.FDConnection1;
end;

function ProximoCodigo(Q: TFDQuery; const Gerador: String): Integer;
begin
  Q.Close;
  Q.SQL.Text:='select gen_id('+Gerador+',1) as CODIGO from RDB$DATABASE';
  Q.Open;
  Result:=Q.FieldByName('CODIGO').AsInteger;
  Q.Close;
end;

procedure SetarTexto(P: TFDParam; const Valor: String);
begin
  if Valor='' then
  begin
    P.DataType:=ftString;
    P.Clear;
  end else
  P.AsString:=Valor;
end;

procedure SetarInteiro(P: TFDParam; Valor: Integer);
begin
  if Valor<=0 then
  begin
    P.DataType:=ftInteger;
    P.Clear;
  end else
  P.AsInteger:=Valor;
end;

function DescricaoTipo(const Tipo: String): String;
begin
  if Tipo='IMAGEM'      then Result:='Imagem' else
  if Tipo='AUDIO'       then Result:='Áudio' else
  if Tipo='VIDEO'       then Result:='Vídeo' else
  if Tipo='DOCUMENTO'   then Result:='Documento' else
  if Tipo='FIGURINHA'   then Result:='Figurinha' else
  if Tipo='LOCALIZACAO' then Result:='Localização' else
  if Tipo='CONTATO'     then Result:='Contato' else
  Result:='Mensagem';
end;

function Resumo(const M: TZapMensagem): String;
//previa da ultima mensagem (ZAC_ULTIMA).
begin
  if M.Tipo='TEXTO' then Result:=M.Texto else
  if M.Texto<>'' then Result:='['+DescricaoTipo(M.Tipo)+'] '+M.Texto else
  if M.Arquivo<>'' then Result:='['+DescricaoTipo(M.Tipo)+'] '+M.Arquivo else
  Result:='['+DescricaoTipo(M.Tipo)+']';
  Result:=TextoWin1252(Result,200);
end;

//###### CONVERSAS #######

function ClienteDoNumero(Q: TFDQuery; const Numero: String): Integer;
//primeiro cliente (os ativos antes) com o numero num dos CLI_FONE1..3. 0 = nenhum.
const Fone='replace(replace(replace(replace(replace(coalesce(CLI_FONE%d,''''),'' '',''''),''-'',''''),''('',''''),'')'',''''),''.'','''')';
var
  Chave: String;
  i: Integer;
begin
  Result:=0;
  Chave:=ChaveFone(Numero);
  if Chave='' then Exit;
  Q.Close;
  Q.SQL.Text:='select CLI_CODIGO, CLI_FONE1, CLI_FONE2, CLI_FONE3 from CLIENTES '+
              'where '+Format(Fone,[1])+' containing :u or '+Format(Fone,[2])+' containing :u or '+Format(Fone,[3])+' containing :u '+
              'order by iif(CLI_STATUS=''I'',1,0), CLI_CODIGO';
  Q.ParamByName('u').AsString:=RightStr(Chave,8);
  Q.Open;
  while (Result=0) and not Q.Eof do
  begin
    for i:=1 to 3 do
      if MesmoFone(Chave,ChaveFone(Q.FieldByName('CLI_FONE'+i.ToString).AsString)) then
      begin
        Result:=Q.FieldByName('CLI_CODIGO').AsInteger;
        Break;
      end;
    Q.Next;
  end;
  Q.Close;
end;

function ConversaExistente(Q: TFDQuery; const Jid: String): Integer;
begin
  Q.Close;
  Q.SQL.Text:='select ZAC_CODIGO from ZAPCONVERSAS where ZAC_JID=:jid';
  Q.ParamByName('jid').AsString:=Jid;
  Q.Open;
  if Q.IsEmpty then Result:=-1 else Result:=Q.FieldByName('ZAC_CODIGO').AsInteger;
  Q.Close;
end;

function ConversaDoJid(Q: TFDQuery; const M: TZapMensagem): Integer;
//conversa do contato; cria na primeira mensagem, na fila (status A, sem vendedor).
var
  Numero: String;
  Cliente: Integer;
begin
  Result:=ConversaExistente(Q,M.Jid);
  if Result>=0 then Exit;

  Numero:=NumeroDoJid(M.Jid);
  Result:=ProximoCodigo(Q,'GEN_ZAPCONVERSAS');
  try
    Q.Close;
    Q.SQL.Text:='insert into ZAPCONVERSAS (ZAC_CODIGO, ZAC_JID, ZAC_NUMERO, ZAC_NOME, ZAC_CLIENTE, ZAC_VENDEDOR, ZAC_STATUS, ZAC_NAOLIDAS, '+
                'ZAC_USUARIO, ZAC_DTCADASTRO, ZAC_DTATUALIZACAO) values (:codigo, :jid, :numero, :nome, :cliente, null, ''A'', 0, '+
                ':usuario, current_date, current_date)';
    Q.ParamByName('codigo').AsInteger:=Result;
    Q.ParamByName('jid').AsString:=M.Jid;
    SetarTexto(Q.ParamByName('numero'),Copy(Numero,1,20));
    if M.Direcao='E' then SetarTexto(Q.ParamByName('nome'),TextoWin1252(M.Nome,100)) else SetarTexto(Q.ParamByName('nome'),'');
    SetarInteiro(Q.ParamByName('cliente'),0);
    SetarTexto(Q.ParamByName('usuario'),Copy(IfThen(M.Usuario<>'',M.Usuario,'WHATSAPP'),1,20));
    Q.ExecSQL;
  except
    on ex:EFDDBEngineException do
      if ex.Kind=ekUKViolated then Result:=ConversaExistente(Q,M.Jid) //outro webhook criou ao mesmo tempo.
      else raise;
  end;

  //o cliente pelo telefone: depois de gravar, para nao segurar a conversa se a busca falhar.
  try
    Cliente:=ClienteDoNumero(Q,Numero);
    if Cliente>0 then
    begin
      Q.Close;
      Q.SQL.Text:='update ZAPCONVERSAS set ZAC_CLIENTE=:cliente where ZAC_CODIGO=:codigo and ZAC_CLIENTE is null';
      Q.ParamByName('cliente').AsInteger:=Cliente;
      Q.ParamByName('codigo').AsInteger:=Result;
      Q.ExecSQL;
    end;
  except
    //sem o cliente, a conversa fica sem vinculo (a tela de atendimento permite vincular).
  end;
end;

procedure AtualizarConversa(Q: TFDQuery; Conversa: Integer; const M: TZapMensagem);
//previa e data da ultima mensagem. Entrada: soma nas nao lidas, atualiza o nome do contato e devolve a conversa encerrada para a fila.
//Saida: zera as nao lidas (quem respondeu leu).
var Nome: String;
begin
  Nome:=TextoWin1252(M.Nome,100);
  Q.Close;
  if M.Direcao='E' then
  Q.SQL.Text:='update ZAPCONVERSAS set ZAC_NAOLIDAS=coalesce(ZAC_NAOLIDAS,0)+1, ZAC_ULTIMA=:ultima, ZAC_DTULTIMA=:datahora, '+
              'ZAC_VENDEDOR=iif(ZAC_STATUS=''F'',null,ZAC_VENDEDOR), ZAC_STATUS=iif(ZAC_STATUS=''F'',''A'',ZAC_STATUS), '+
              'ZAC_DTATUALIZACAO=current_date'+IfThen(Nome<>'',', ZAC_NOME=:nome','')+' where ZAC_CODIGO=:codigo' else
  Q.SQL.Text:='update ZAPCONVERSAS set ZAC_NAOLIDAS=0, ZAC_ULTIMA=:ultima, ZAC_DTULTIMA=:datahora, ZAC_DTATUALIZACAO=current_date '+
              'where ZAC_CODIGO=:codigo';
  SetarTexto(Q.ParamByName('ultima'),Resumo(M));
  Q.ParamByName('datahora').AsDateTime:=M.DataHora;
  if (M.Direcao='E') and (Nome<>'') then Q.ParamByName('nome').AsString:=Nome;
  Q.ParamByName('codigo').AsInteger:=Conversa;
  Q.ExecSQL;
end;

procedure AssumirConversa(Q: TFDQuery; Conversa: Integer; const M: TZapMensagem);
//quem assume primeiro fica com a conversa: so pega a que esta sem responsavel ou que nao esta em atendimento.
begin
  Q.Close;
  Q.SQL.Text:='update ZAPCONVERSAS set ZAC_VENDEDOR=:vendedor, ZAC_STATUS=''E'', ZAC_USUARIO=:usuario, ZAC_DTATUALIZACAO=current_date '+
              'where ZAC_CODIGO=:codigo and (ZAC_VENDEDOR is null or ZAC_STATUS<>''E'')';
  Q.ParamByName('vendedor').AsInteger:=M.Vendedor;
  SetarTexto(Q.ParamByName('usuario'),Copy(M.Usuario,1,20));
  Q.ParamByName('codigo').AsInteger:=Conversa;
  Q.ExecSQL;
end;

//###### MENSAGENS #######

function NovaMensagem: TZapMensagem;
begin
  Result.IdWhats:='';
  Result.Jid:='';
  Result.Nome:='';
  Result.Direcao:='';
  Result.Tipo:='TEXTO';
  Result.Texto:='';
  Result.Arquivo:='';
  Result.MimeType:='';
  Result.Status:='';
  Result.DataHora:=Now;
  Result.Usuario:='';
  Result.Vendedor:=0;
  Result.Assumir:=False;
  Result.Televendas:=0;
end;

function AbrirConversa(DM: TDMFirenet; const Jid: String; Cliente: Integer; const Usuario: String): Integer;
//conversa do jid (cria na fila, sem mensagens, se ainda nao existir), para comecar a conversar com um numero. Com o Cliente, liga a
//conversa a ele se ainda nao tiver cliente.
var
  Q: TFDQuery;
  M: TZapMensagem;
begin
  if Jid='' then raise Exception.Create('Número não informado.');
  Q:=NovaQuery(DM);
  try
    M:=NovaMensagem;
    M.Jid:=Jid;
    M.Direcao:='S';
    M.Usuario:=Usuario;
    Result:=ConversaDoJid(Q,M);
    if Cliente>0 then
    begin
      Q.Close;
      Q.SQL.Text:='update ZAPCONVERSAS set ZAC_CLIENTE=:cliente where ZAC_CODIGO=:codigo and ZAC_CLIENTE is null';
      Q.ParamByName('cliente').AsInteger:=Cliente;
      Q.ParamByName('codigo').AsInteger:=Result;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

function ConversaDaMensagem(Q: TFDQuery; const IdWhats: String): Integer;
//ZAM_CONVERSA da mensagem ja gravada; -1 = mensagem nova.
begin
  Q.Close;
  Q.SQL.Text:='select ZAM_CONVERSA from ZAPMENSAGENS where ZAM_IDWHATS=:id';
  Q.ParamByName('id').AsString:=IdWhats;
  Q.Open;
  if Q.IsEmpty then Result:=-1 else Result:=Q.FieldByName('ZAM_CONVERSA').AsInteger;
  Q.Close;
end;

function GravarMensagem(DM: TDMFirenet; const M: TZapMensagem): Integer;
//grava a mensagem e atualiza a conversa; devolve o ZAC_CODIGO. A mesma mensagem chega duas vezes quando sai pelo Angus (o envio e o
//webhook): a segunda so completa o usuario, o vendedor e o status, na conversa em que a primeira entrou (o jid pode vir diferente:
//@lid num, telefone no outro).
var
  Q: TFDQuery;
  Nova: Boolean;
  Codigo: Integer;
begin
  if (M.IdWhats='') or (M.Jid='') then raise Exception.Create('Mensagem do WhatsApp sem identificação.');
  Q:=NovaQuery(DM);
  try
    Nova:=False;
    Result:=ConversaDaMensagem(Q,M.IdWhats);
    if Result<0 then
    try
      Result:=ConversaDoJid(Q,M);
      Codigo:=ProximoCodigo(Q,'GEN_ZAPMENSAGENS');
      Q.SQL.Text:='insert into ZAPMENSAGENS (ZAM_CODIGO, ZAM_CONVERSA, ZAM_IDWHATS, ZAM_DIRECAO, ZAM_TIPO, ZAM_TEXTO, ZAM_ARQUIVO, '+
                  'ZAM_MIMETYPE, ZAM_STATUS, ZAM_DATAHORA, ZAM_USUARIO, ZAM_VENDEDOR, ZAM_TELEVENDAS) values (:codigo, :conversa, :id, '+
                  ':direcao, :tipo, :texto, :arquivo, :mimetype, :status, :datahora, :usuario, :vendedor, :televendas)';
      Q.ParamByName('codigo').AsInteger:=Codigo;
      Q.ParamByName('conversa').AsInteger:=Result;
      Q.ParamByName('id').AsString:=Copy(M.IdWhats,1,100);
      Q.ParamByName('direcao').AsString:=M.Direcao;
      Q.ParamByName('tipo').AsString:=Copy(M.Tipo,1,20);
      if M.Texto='' then
      begin
        Q.ParamByName('texto').DataType:=ftBlob;
        Q.ParamByName('texto').Clear;
      end else
      Q.ParamByName('texto').AsBlob:=UTF8Encode(M.Texto);
      SetarTexto(Q.ParamByName('arquivo'),TextoWin1252(M.Arquivo,200));
      SetarTexto(Q.ParamByName('mimetype'),Copy(M.MimeType,1,100));
      SetarTexto(Q.ParamByName('status'),M.Status);
      Q.ParamByName('datahora').AsDateTime:=M.DataHora;
      SetarTexto(Q.ParamByName('usuario'),Copy(M.Usuario,1,20));
      SetarInteiro(Q.ParamByName('vendedor'),M.Vendedor);
      SetarInteiro(Q.ParamByName('televendas'),M.Televendas);
      Q.ExecSQL;
      Nova:=True;
    except
      on ex:EFDDBEngineException do
        if ex.Kind=ekUKViolated then Result:=ConversaDaMensagem(Q,M.IdWhats) //o webhook gravou ao mesmo tempo: segue como repetida.
        else raise;
    end;

    if Nova then AtualizarConversa(Q,Result,M) else
    begin
      if (M.Usuario<>'') or (M.Vendedor>0) or (M.Televendas>0) then
      begin
        Q.Close;
        Q.SQL.Text:='update ZAPMENSAGENS set ZAM_USUARIO=coalesce(ZAM_USUARIO,:usuario), ZAM_VENDEDOR=coalesce(ZAM_VENDEDOR,:vendedor), '+
                    'ZAM_TELEVENDAS=coalesce(ZAM_TELEVENDAS,:televendas) where ZAM_IDWHATS=:id';
        SetarTexto(Q.ParamByName('usuario'),Copy(M.Usuario,1,20));
        SetarInteiro(Q.ParamByName('vendedor'),M.Vendedor);
        SetarInteiro(Q.ParamByName('televendas'),M.Televendas);
        Q.ParamByName('id').AsString:=M.IdWhats;
        Q.ExecSQL;
      end;
      if M.Status<>'' then AtualizarStatusMensagem(DM,M.IdWhats,M.Status);
    end;

    if M.Assumir and (M.Vendedor>0) then AssumirConversa(Q,Result,M);
  finally
    Q.Free;
  end;
end;

procedure AtualizarStatusMensagem(DM: TDMFirenet; const IdWhats, Status: String);
//status das mensagens enviadas, sem voltar atras (o WhatsApp manda entregue depois de lida as vezes): P < E < R < L. X so sobre P e E.
var
  Q: TFDQuery;
  Atual: String;
  function Ordem(const S: String): Integer;
  begin
    Result:=Pos(S,'PERL');
    if S='' then Result:=0;
  end;
begin
  if (IdWhats='') or (Status='') then Exit;
  Q:=NovaQuery(DM);
  try
    Q.SQL.Text:='select ZAM_STATUS from ZAPMENSAGENS where ZAM_IDWHATS=:id and ZAM_DIRECAO=''S''';
    Q.ParamByName('id').AsString:=IdWhats;
    Q.Open;
    if Q.IsEmpty then Exit; //mensagem que nao esta no historico (ou de entrada).
    Atual:=Q.FieldByName('ZAM_STATUS').AsString;
    Q.Close;
    if Status='X' then
    begin
      if Ordem(Atual)>2 then Exit;
    end else
    if (Atual<>'X') and (Ordem(Status)<=Ordem(Atual)) then Exit;

    Q.SQL.Text:='update ZAPMENSAGENS set ZAM_STATUS=:status where ZAM_IDWHATS=:id';
    Q.ParamByName('status').AsString:=Status;
    Q.ParamByName('id').AsString:=IdWhats;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function StatusEvolution(const Status: String): String;
//status das mensagens na Evolution (Baileys) para o ZAM_STATUS.
var S: String;
begin
  S:=UpperCase(Status);
  if S='PENDING'      then Result:='P' else
  if S='SERVER_ACK'   then Result:='E' else
  if S='DELIVERY_ACK' then Result:='R' else
  if (S='READ') or (S='PLAYED') then Result:='L' else
  if S='ERROR'        then Result:='X' else
  Result:='';
end;

function PrimeiroTipo(Msg: TJSONValue): String;
//nome do conteudo da mensagem (imageMessage, conversation...), quando a Evolution nao manda o messageType.
var Par: TJSONPair;
begin
  Result:='';
  if not (Msg is TJSONObject) then Exit;
  for Par in TJSONObject(Msg) do
    if (Par.JsonString.Value<>'messageContextInfo') and (Par.JsonString.Value<>'base64') then
    Exit(Par.JsonString.Value);
end;

function DataHoraWebhook(Dados: TJSONValue): TDateTime;
//messageTimestamp em segundos (UTC), as vezes em texto ou no formato Long do Baileys ({low, high}).
var
  X: TJSONValue;
  N: Int64;
begin
  N:=0;
  X:=Dados.FindValue('messageTimestamp');
  if X is TJSONNumber then N:=TJSONNumber(X).AsInt64 else
  if X is TJSONString then N:=StrToInt64Def(X.Value,0) else
  if X is TJSONObject then N:=StrToInt64Def(ValorJSON(X,'low'),0);
  if N>9999999999 then N:=N div 1000; //milissegundos
  if N>0 then Result:=UnixToDateTime(N,False) else Result:=Now;
end;

function MensagemDoWebhook(Dados: TJSONValue; out M: TZapMensagem): Boolean;
//data do messages.upsert/send.message da Evolution. False = evento que nao entra no historico (grupo, status, reacao, apagada...).
var
  Msg, Conteudo: TJSONValue;
  Jid, Alt, Tipo: String;
  i: Integer;
begin
  Result:=False;
  M:=NovaMensagem;
  if not (Dados is TJSONObject) then Exit;

  M.IdWhats:=ValorJSON(Dados,'key.id');
  Jid:=ValorJSON(Dados,'key.remoteJid');
  //contato com LID (identificador sem o telefone): a Evolution manda o telefone no remoteJidAlt/senderPn quando sabe.
  if EndsText('@lid',Jid) then
    for i:=1 to 2 do
    begin
      if i=1 then Alt:=ValorJSON(Dados,'key.remoteJidAlt') else Alt:=ValorJSON(Dados,'key.senderPn');
      if (Alt<>'') and (Pos('@',Alt)=0) then Alt:=Alt+'@s.whatsapp.net';
      if EndsText('@s.whatsapp.net',Alt) then
      begin
        Jid:=Alt;
        Break;
      end;
    end;
  if EndsText('@c.us',Jid) then Jid:=Copy(Jid,1,Pos('@',Jid))+'s.whatsapp.net';
  if (M.IdWhats='') or (Jid='') or EndsText('@g.us',Jid) or EndsText('@broadcast',Jid) or EndsText('@newsletter',Jid) then Exit;
  M.Jid:=Jid;

  if SameText(ValorJSON(Dados,'key.fromMe'),'true') then
  begin
    M.Direcao:='S';
    M.Status:=StatusEvolution(ValorJSON(Dados,'status'));
    if M.Status='' then M.Status:='E';
  end else
  begin
    M.Direcao:='E';
    M.Status:='R';
    M.Nome:=ValorJSON(Dados,'pushName');
  end;
  M.DataHora:=DataHoraWebhook(Dados);

  //conteudo: desembrulha as mensagens temporarias, de visualizacao unica e documento com legenda.
  Msg:=Dados.FindValue('message');
  Tipo:=ValorJSON(Dados,'messageType');
  if Tipo='' then Tipo:=PrimeiroTipo(Msg);
  for i:=1 to 3 do
  begin
    if (Msg=nil) or not ((Tipo='ephemeralMessage') or (Tipo='viewOnceMessage') or (Tipo='viewOnceMessageV2') or
                         (Tipo='documentWithCaptionMessage')) then Break;
    Msg:=Msg.FindValue(Tipo+'.message');
    Tipo:=PrimeiroTipo(Msg);
  end;
  if Msg=nil then Exit;
  Conteudo:=Msg.FindValue(Tipo);

  if (Tipo='reactionMessage') or (Tipo='protocolMessage') or (Tipo='senderKeyDistributionMessage') or (Tipo='editedMessage') or
     (Tipo='pollUpdateMessage') or (Tipo='keepInChatMessage') or (Tipo='pinInChatMessage') or (Tipo='') then Exit;

  if Tipo='conversation' then
  begin
    M.Tipo:='TEXTO';
    M.Texto:=ValorJSON(Msg,'conversation');
  end else
  if Tipo='extendedTextMessage' then
  begin
    M.Tipo:='TEXTO';
    M.Texto:=ValorJSON(Conteudo,'text');
  end else
  if (Tipo='imageMessage') or (Tipo='videoMessage') or (Tipo='audioMessage') or (Tipo='documentMessage') or (Tipo='stickerMessage') then
  begin
    if Tipo='imageMessage' then M.Tipo:='IMAGEM' else
    if Tipo='videoMessage' then M.Tipo:='VIDEO' else
    if Tipo='audioMessage' then M.Tipo:='AUDIO' else
    if Tipo='documentMessage' then M.Tipo:='DOCUMENTO' else
    M.Tipo:='FIGURINHA';
    M.Texto:=ValorJSON(Conteudo,'caption');
    M.Arquivo:=ValorJSON(Conteudo,'fileName');
    M.MimeType:=ValorJSON(Conteudo,'mimetype');
  end else
  if (Tipo='locationMessage') or (Tipo='liveLocationMessage') then
  begin
    M.Tipo:='LOCALIZACAO';
    M.Texto:=Trim(ValorJSON(Conteudo,'name')+' '+ValorJSON(Conteudo,'address'));
    M.Arquivo:=ValorJSON(Conteudo,'degreesLatitude')+','+ValorJSON(Conteudo,'degreesLongitude');
  end else
  if (Tipo='contactMessage') or (Tipo='contactsArrayMessage') then
  begin
    M.Tipo:='CONTATO';
    M.Texto:=ValorJSON(Conteudo,'displayName');
  end else
  begin
    M.Tipo:='OUTRO';
    M.Texto:='['+Tipo+']';
  end;
  Result:=True;
end;

end.
