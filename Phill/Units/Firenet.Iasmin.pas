//Atualizacoes:
//2026.11.30 - Criada: IAsmin (consultas com IA) do Firenet no Angus. Usa as units Iasmin* do Firenet (Firenet\Units), sem copia:
//             a configuracao e o log ficam nas tabelas IASMIN/IASMINLOGS da base da empresa, e os .md em <pasta do Phill>\IAsmin.
//2026.11.30 - Op criarusuario: cria o usuario de leitura IASMIN (CriarUsuarioDaIAsmin1Click do FormSQLEditor do Firenet) e grava na IASMIN.
//2026.11.30 - criarusuario: DDL numa conexao propria (fechar a conexao do DM depois dos GRANTs dava 500 no Horse); erro ao fechar conexoes vai para o log.
//2026.11.30 - Usuario de leitura fixo (USUARIO_LEITURA/SENHA_LEITURA do IasminConfigDados), fora da configuracao; chave da API em texto, volta para o front. criarusuario nao grava mais na IASMIN e nao poe o objeto do usuario na resposta (dava 500).
unit Firenet.Iasmin;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Perguntar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Executar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Historico(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Configuracao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function SalvarConfiguracao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function TestarConexao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function CriarUsuario(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.IASMIN: ';

implementation
uses Data.DB, System.StrUtils, System.Diagnostics, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Comp.Client,
  Acessos, Funcoes, IasminConfigDados, IasminMotor, IasminValidadorSQL;

type
  //consumo somado das chamadas a IA de uma requisicao (pergunta + correcao).
  TUsoIA = record
    Chamadas, Entrada, Cache, Saida: Integer;
    AvisoLog: String;
  end;

function ExecutarConsulta(DM: TDMFirenet; const Cfg: TIAConfig; const SQL: String; const Moeda: TArray<String>; out Erro: String): TJSONObject; forward;
function ValidarExecutar(DM: TDMFirenet; const Cfg: TIAConfig; var SQL: String; const Moeda: TArray<String>; out Erro: String; out Recusado: Boolean): TJSONObject; forward;
procedure GravarLogIA(DM: TDMFirenet; const R: TIAResultado; const Apelido: String; var Uso: TUsoIA); forward;
function TextoUso(const Uso: TUsoIA): String; forward;
function ArrayDe(const Lista: TArray<String>): TJSONArray; forward;
function ConfigDaTela(DM: TDMFirenet; Req: THorseRequest): TIAConfig; forward;
function RetornoErro(const Mensagem: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/iasmin', VerificarOperacao);
  //controle de acessos (Acessos.pas): todas as operacoes sao controladas.
  RegistrarFuncao('firenet/iasmin','perguntar',    'IAsmin','Perguntar');
  RegistrarFuncao('firenet/iasmin','executar',     'IAsmin','Executar SQL editado');
  RegistrarFuncao('firenet/iasmin','historico',    'IAsmin','Histórico');
  RegistrarFuncao('firenet/iasmin','configuracao', 'IAsmin','Ver configuração');
  RegistrarFuncao('firenet/iasmin','salvarconfig', 'IAsmin','Alterar configuração');
  RegistrarFuncao('firenet/iasmin','testarconexao','IAsmin','Testar conexão');
  RegistrarFuncao('firenet/iasmin','criarusuario', 'IAsmin','Criar usuário de leitura');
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

      if Operacao='perguntar'     then Res.Send( Perguntar(DM,Req)          ).Status(200) else
      if Operacao='executar'      then Res.Send( Executar(DM,Req)           ).Status(200) else
      if Operacao='historico'     then Res.Send( Historico(DM,Req)          ).Status(200) else
      if Operacao='configuracao'  then Res.Send( Configuracao(DM,Req)       ).Status(200) else
      if Operacao='salvarconfig'  then Res.Send( SalvarConfiguracao(DM,Req) ).Status(200) else
      if Operacao='testarconexao' then Res.Send( TestarConexao(DM,Req)      ).Status(200) else
      if Operacao='criarusuario'  then Res.Send( CriarUsuario(DM,Req)       ).Status(200) else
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
    try
      FreeAndNil(DM);
    except on ex:Exception do
      FormMain.Logar(PrefixLog+'erro ao liberar o DM ('+Operacao+'): '+ex.Message); //a resposta ja foi enviada; sem isso o Horse troca por 500.
    end;
  end;
end;

function Perguntar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao BtnPerguntarClick/AoReceber/ExecutarSQL do FormIasminConsulta: a IA gera o SQL, o validador confere,
//a consulta roda numa conexao propria (usuario de leitura, transacao read-only) e, se o Firebird recusar,
//a IA recebe o erro e corrige uma vez. Aqui tudo acontece na mesma requisicao.
var
  Retorno, Dados, Resultado, Usuario: TJSONObject;
  Cfg: TIAConfig;
  Ctx: TIAContexto;
  Motor: TIAMotor;
  R: TIAResultado;
  Uso: TUsoIA;
  Pergunta, Motivo, Apelido, SQL, Explicacao, ErroSQL: String;
  Moeda: TArray<String>;
  Recusado, Corrigido: Boolean;
begin
  Usuario:=nil;
  Ctx:=nil;
  Motor:=nil;
  try
    try
      //texto livre: so vai para a IA e para o log (parametro), por isso sem o San.
      Pergunta:=Trim(Req.ContentFields.Field('PERGUNTA').AsString);
      Obrigatorio(Pergunta,'Pergunta');

      Usuario:=GetUserFromToken(Req);
      Apelido:=Usuario.GetValue<String>('USU_APELIDO');

      FormMain.Logar(PrefixLog+'(perguntar) '+Apelido+': '+Copy(Pergunta,1,200));

      Cfg:=CarregarConfig(DM.FDConnection1);
      if not Cfg.Configurado(Motivo) then
      raise Exception.Create('A IA ainda não está configurada. '+Motivo);

      Ctx:=TIAContexto.Create(PastaContexto);
      Motor:=TIAMotor.Create(Cfg,Ctx);

      Uso:=Default(TUsoIA);
      R:=Motor.Perguntar(Pergunta);
      GravarLogIA(DM,R,Apelido,Uso);
      if not R.Ok then
      raise Exception.Create(R.Erro);

      SQL:=R.SQL;
      Explicacao:=R.Explicacao;
      Moeda:=R.ColunasMoeda;
      Corrigido:=False;
      ErroSQL:='';
      Resultado:=nil;

      if SQL='' then
      ErroSQL:='A IA não gerou consulta.' else
      begin
        Resultado:=ValidarExecutar(DM,Cfg,SQL,Moeda,ErroSQL,Recusado);
        //o validador recusou: nao pede correcao (como no Firenet). O Firebird recusou: a IA corrige uma vez.
        if (Resultado=nil) and not Recusado then
        begin
          Corrigido:=True;
          FormMain.Logar(PrefixLog+'(perguntar) o banco recusou o SQL, pedindo correcao: '+ErroSQL);
          R:=Motor.Corrigir(SQL,ErroSQL);
          GravarLogIA(DM,R,Apelido,Uso);
          if not R.Ok then
          ErroSQL:='Erro ao executar a consulta:'+sLineBreak+ErroSQL+sLineBreak+sLineBreak+'A IA não conseguiu corrigir: '+R.Erro else
          if R.SQL='' then
          ErroSQL:='Erro ao executar a consulta:'+sLineBreak+ErroSQL+sLineBreak+sLineBreak+'A IA não gerou a correção.' else
          begin
            SQL:=R.SQL;
            Explicacao:=R.Explicacao;
            Moeda:=R.ColunasMoeda;
            Resultado:=ValidarExecutar(DM,Cfg,SQL,Moeda,ErroSQL,Recusado); //sem nova correcao (evita laco).
            if (Resultado=nil) and Recusado then
            ErroSQL:='Consulta não executada: '+ErroSQL else
            if Resultado=nil then
            ErroSQL:='Erro ao executar a consulta:'+sLineBreak+ErroSQL;
          end;
        end else
        if Resultado=nil then
        ErroSQL:='Consulta não executada: '+ErroSQL;
      end;

      Dados:=TJSONObject.Create;
      Dados.AddPair('PERGUNTA',Pergunta);
      Dados.AddPair('SQL',SQL);
      Dados.AddPair('EXPLICACAO',Explicacao);
      Dados.AddPair('MOEDA',ArrayDe(Moeda));
      Dados.AddPair('CORRIGIDO',IfThen(Corrigido,'S','N'));
      Dados.AddPair('ERROSQL',ErroSQL);
      Dados.AddPair('USO',TextoUso(Uso));
      if Resultado<>nil then
      Dados.AddPair('RESULTADO',Resultado) else
      Dados.AddPair('RESULTADO',TJSONNull.Create);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',Dados);
      Result:=Retorno;

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(perguntar) erro: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    FreeAndNil(Motor);
    FreeAndNil(Ctx);
    FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
  end;
end;

function Executar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao BtnExecutarClick: executa o SQL editado na tela, sem a IA e sem correcao automatica.
var
  Retorno, Dados, Resultado: TJSONObject;
  Cfg: TIAConfig;
  SQL, ErroSQL, Lista, Nome: String;
  Moeda: TArray<String>;
  Recusado: Boolean;
begin
  try
    //o SQL vai como veio (sem o San): quem barra comandos que nao sao SELECT e o ValidarSQL,
    //e a consulta roda com o usuario de leitura numa transacao read-only.
    SQL:=Req.ContentFields.Field('SQL').AsString;
    Obrigatorio(Trim(SQL),'SQL');
    //colunas em R$ informadas pela IA na ultima pergunta (separadas por virgula).
    Lista:=San(Req.ContentFields.Field('MOEDA').AsString,0);
    Moeda:=nil;
    for Nome in Lista.Split([',']) do
    if Trim(Nome)<>'' then
    Moeda:=Moeda+[UpperCase(Trim(Nome))];

    FormMain.Logar(PrefixLog+'(executar) '+Copy(SQL,1,200));

    Cfg:=CarregarConfig(DM.FDConnection1);

    Resultado:=ValidarExecutar(DM,Cfg,SQL,Moeda,ErroSQL,Recusado);
    if Resultado=nil then
    begin
      if Recusado then
      raise Exception.Create('Consulta não executada: '+ErroSQL) else
      raise Exception.Create('Erro ao executar a consulta:'+sLineBreak+ErroSQL);
    end;

    Dados:=TJSONObject.Create;
    Dados.AddPair('SQL',SQL);
    Dados.AddPair('MOEDA',ArrayDe(Moeda));
    Dados.AddPair('RESULTADO',Resultado);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Dados);
    Result:=Retorno;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Historico(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//aba de historico do FormIasminConsulta (TBIasminLogs do DataMod2): chamadas a IA, da mais nova para a mais antiga.
var
  Retorno: TJSONObject;
  Pagina, Registros, Skip: Integer;
  Where, IAL_PERGUNTA, IAL_USUARIO: String;
begin
  try
    Pagina      :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    if Pagina<1 then Pagina:=1;
    IAL_PERGUNTA:=San(Req.ContentFields.Field('IAL_PERGUNTA').AsString);
    IAL_USUARIO :=San(Req.ContentFields.Field('IAL_USUARIO').AsString);
    Where:='';
    if IAL_PERGUNTA<>'' then Where:=Where+' and IAL_PERGUNTA containing '+QuotedStr(IAL_PERGUNTA);
    if IAL_USUARIO<>''  then Where:=Where+' and IAL_USUARIO='+QuotedStr(IAL_USUARIO);

    FormMain.Logar(PrefixLog+'(historico) Pagina: '+Pagina.ToString);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first('+Registros.ToString+') skip('+Skip.ToString+') '+
      'IAL_CODIGO, IAL_DTCADASTRO, IAL_HRCADASTRO, IAL_ETAPA, IAL_MODELO, IAL_ENTRADA, IAL_CACHE, IAL_SAIDA, '+
      'IAL_PERGUNTA, IAL_SQL, IAL_EXPLICACAO, IAL_ERRO, IAL_USUARIO '+
      'from IASMINLOGS where 1=1 '+Where+' order by IAL_CODIGO desc');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Configuracao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//dados do FormIasminConfig. A chave da API volta em texto (decisao do usuario). O usuario de leitura nao e configuravel:
//e sempre o USUARIO_LEITURA. As opcoes dos combos vem das constantes do IasminConfigDados.
var
  Retorno, Dados, Item: TJSONObject;
  Lista: TJSONArray;
  Cfg: TIAConfig;
  P: TIAProvedor;
  M: TIAModoContexto;
  I: Integer;
  Motivo: String;
begin
  try
    FormMain.Logar(PrefixLog+'(configuracao)');

    Cfg:=CarregarConfig(DM.FDConnection1);

    Dados:=TJSONObject.Create;
    Dados.AddPair('PROVEDOR',IntToStr(Ord(Cfg.Provedor)));
    Dados.AddPair('MODELO',Cfg.Modelo);
    Dados.AddPair('CHAVEAPI',Cfg.ApiKey);
    Dados.AddPair('URLBASE',Cfg.UrlBase);
    Dados.AddPair('ESFORCO',Cfg.Esforco);
    Dados.AddPair('CONTEXTO',IntToStr(Ord(Cfg.ModoContexto)));
    Dados.AddPair('MAXLINHAS',IntToStr(Cfg.MaxLinhas));
    Dados.AddPair('TEMPOIA',IntToStr(Cfg.TimeoutSeg));
    Dados.AddPair('TEMPOSQL',IntToStr(Cfg.TimeoutSQLSeg));
    Dados.AddPair('MODELO_PADRAO',MODELO_PADRAO_ANTHROPIC);
    Cfg.Configurado(Motivo);
    Dados.AddPair('PENDENCIA',Motivo); //o que falta para a IA funcionar ('' = pronta).

    Lista:=TJSONArray.Create;
    for P:=Low(TIAProvedor) to High(TIAProvedor) do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('value',IntToStr(Ord(P)));
      Item.AddPair('label',NOMES_PROVEDOR[P]);
      Lista.AddElement(Item);
    end;
    Dados.AddPair('PROVEDORES',Lista);

    Lista:=TJSONArray.Create;
    for I:=Low(NOMES_ESFORCO) to High(NOMES_ESFORCO) do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('value',VALORES_ESFORCO[I]);
      Item.AddPair('label',NOMES_ESFORCO[I]);
      Lista.AddElement(Item);
    end;
    Dados.AddPair('ESFORCOS',Lista);

    Lista:=TJSONArray.Create;
    for M:=Low(TIAModoContexto) to High(TIAModoContexto) do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('value',IntToStr(Ord(M)));
      Item.AddPair('label',NOMES_MODO[M]);
      Lista.AddElement(Item);
    end;
    Dados.AddPair('MODOS',Lista);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Dados);
    Result:=Retorno;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function SalvarConfiguracao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao BtnSalvarClick do FormIasminConfig (UPDATE OR INSERT em IASMIN pelo SalvarConfig).
//Sem tudo configurado, grava assim mesmo e devolve a pendencia (o front pergunta antes).
var
  Usuario: TJSONObject;
  Cfg: TIAConfig;
begin
  Usuario:=nil;
  try
    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(salvarconfig)');

    Cfg:=ConfigDaTela(DM,Req);
    SalvarConfig(DM.FDConnection1,Cfg,Usuario.GetValue<String>('USU_APELIDO'));

    Result:=Configuracao(DM,Req);

  except on ex:Exception do
    Result:=RetornoErro('Não foi possível gravar a configuração na tabela IASMIN: '+ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function TestarConexao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao BtnTestarClick do FormIasminConfig: testa com os dados da tela, sem gravar.
var
  Retorno: TJSONObject;
  Cfg: TIAConfig;
  Msg: String;
begin
  try
    FormMain.Logar(PrefixLog+'(testarconexao)');

    Cfg:=ConfigDaTela(DM,Req);
    if not Cfg.Configurado(Msg) then
    raise Exception.Create(Msg);

    if not TIAMotor.TestarConexao(Cfg,Msg) then
    raise Exception.Create(Msg);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Msg);
    Result:=Retorno;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function CriarUsuario(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao CriarUsuarioDaIAsmin1Click do FormSQLEditor do Firenet: cria o usuario de leitura (USUARIO_LEITURA/SENHA_LEITURA
//do IasminConfigDados) se nao existir, tira o acesso as tabelas bloqueadas e da SELECT nas demais tabelas e views da base da
//empresa. Exige que o usuario da empresa (EMP_DBUSER) possa criar usuarios no Firebird.
const
  //manter igual ao CriarUsuarioDaIAsmin1Click do Firenet.
  BLOQUEADAS: array[0..10] of string = ('PARAMETROS', 'EMPRESA', 'EMAILSCONTAS', 'ZAPINSTANCIAS', 'USUARIOS', 'ACESSOS', 'SQLS', 'IASMIN', 'IASMINLOGS', 'TELAS', 'COMPONENTES');
var
  Retorno: TJSONObject;
  Conexao: TFDConnection;
  Query: TFDQuery;
  Transacao: TFDTransaction;
  Tabelas: TArray<String>;
  Tabela, Lista, Msg: String;
begin
  Conexao:=TFDConnection.Create(nil);
  Query:=TFDQuery.Create(nil);
  Transacao:=TFDTransaction.Create(nil);
  try
    try
      FormMain.Logar(PrefixLog+'(criarusuario)');

      Lista:='';
      for Tabela in BLOQUEADAS do
      Lista:=Lista+IfThen(Lista<>'',', ')+QuotedStr(Tabela);

      //conexao e transacao proprias na base da empresa (mesmo usuario do DM), com um commit no fim, como no Firenet.
      Conexao.LoginPrompt:=False;
      Conexao.Params.Assign(DM.FDConnection1.Params);
      Conexao.Connected:=True;
      Transacao.Connection:=Conexao;
      Query.Connection:=Conexao;
      Query.Transaction:=Transacao;
      Query.ResourceOptions.ParamCreate:=False;
      Transacao.StartTransaction;
      try
        //1) cria o usuario, se nao existir.
        Query.Open('SELECT COUNT(*) FROM SEC$USERS WHERE SEC$USER_NAME = '+QuotedStr(USUARIO_LEITURA));
        if Query.Fields[0].AsInteger=0 then
        begin
          Query.Close;
          Query.ExecSQL('CREATE USER '+USUARIO_LEITURA+' PASSWORD '+QuotedStr(SENHA_LEITURA));
          Msg:='Usuário '+USUARIO_LEITURA+' criado.';
        end else
        Msg:='Usuário '+USUARIO_LEITURA+' já existia.';
        Query.Close;

        //2) tira o acesso as tabelas bloqueadas (se ja tinha).
        for Tabela in BLOQUEADAS do
        try
          Query.ExecSQL('REVOKE ALL ON "'+Tabela+'" FROM USER '+USUARIO_LEITURA);
        except
          //tabela inexistente ou permissao que nao havia.
        end;

        //3) SELECT nas demais tabelas e views.
        Tabelas:=nil;
        Query.Open(
          'SELECT TRIM(RDB$RELATION_NAME) FROM RDB$RELATIONS '+
          'WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 '+
          '  AND RDB$RELATION_NAME NOT IN ('+Lista+')');
        while not Query.Eof do
        begin
          Tabelas:=Tabelas+[Query.Fields[0].AsString];
          Query.Next;
        end;
        Query.Close;

        for Tabela in Tabelas do
        Query.ExecSQL('GRANT SELECT ON "'+Tabela+'" TO USER '+USUARIO_LEITURA);

        Transacao.Commit;
      except
        Query.Close;
        if Transacao.Active then Transacao.Rollback;
        raise;
      end;
      Msg:=Msg+' Leitura liberada em '+IntToStr(Length(Tabelas))+' tabelas.';

      FormMain.Logar(PrefixLog+'(criarusuario) '+Msg);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',Msg);
      Result:=Retorno;

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(criarusuario) erro: '+ex.Message);
        Result:=RetornoErro('Erro ao configurar o usuário '+USUARIO_LEITURA+': '+ex.Message);
      end;
    end;
  finally
    FreeAndNil(Query);
    FreeAndNil(Transacao);
    try
      FreeAndNil(Conexao);
    except on ex:Exception do
      FormMain.Logar(PrefixLog+'(criarusuario) erro ao fechar a conexao: '+ex.Message); //o DDL ja foi confirmado.
    end;
  end;
end;

//###### AUXILIARES #######

function RetornoErro(const Mensagem: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Mensagem);
end;

function ArrayDe(const Lista: TArray<String>): TJSONArray;
var S: String;
begin
  Result:=TJSONArray.Create;
  for S in Lista do
  Result.Add(S);
end;

function TextoUso(const Uso: TUsoIA): String;
begin
  Result:=Format('IA: %d chamada(s), tokens entrada %d (cache %d), saída %d',[Uso.Chamadas,Uso.Entrada,Uso.Cache,Uso.Saida]);
  if Uso.AvisoLog<>'' then
  Result:=Result+' | log não gravado: '+Uso.AvisoLog;
end;

procedure GravarLogIA(DM: TDMFirenet; const R: TIAResultado; const Apelido: String; var Uso: TUsoIA);
//log em IASMINLOGS (como o AoReceber do Firenet) e soma do consumo. O log nunca derruba a consulta.
var
  Log: TIALog;
  ErroLog: String;
begin
  Inc(Uso.Chamadas,R.Chamadas);
  Inc(Uso.Entrada,R.TokensEntrada);
  Inc(Uso.Cache,R.TokensCache);
  Inc(Uso.Saida,R.TokensSaida);
  if R.Log.Etapa='' then
  Exit;
  Log:=R.Log;
  Log.Usuario:=Apelido;
  ErroLog:=GravarLog(DM.FDConnection1,Log);
  if ErroLog<>'' then
  Uso.AvisoLog:=ErroLog;
end;

function ConfigDaTela(DM: TDMFirenet; Req: THorseRequest): TIAConfig;
//LerTela do FormIasminConfig. Parte da configuracao gravada; o usuario de leitura (IAS_USER/IAS_PASSWORD) fica como esta,
//porque a consulta usa sempre o USUARIO_LEITURA.
var
  N: Integer;
begin
  Result:=CarregarConfig(DM.FDConnection1);

  N:=SoNumeros(Req.ContentFields.Field('PROVEDOR').AsString);
  if (N<Ord(Low(TIAProvedor))) or (N>Ord(High(TIAProvedor))) then
  raise Exception.Create('Provedor de IA inválido.');
  Result.Provedor:=TIAProvedor(N);

  N:=SoNumeros(Req.ContentFields.Field('CONTEXTO').AsString);
  if (N<Ord(Low(TIAModoContexto))) or (N>Ord(High(TIAModoContexto))) then
  raise Exception.Create('Envio do contexto inválido.');
  Result.ModoContexto:=TIAModoContexto(N);

  Result.Modelo :=Trim(San(Req.ContentFields.Field('MODELO').AsString,0));
  Result.UrlBase:=Trim(San(Req.ContentFields.Field('URLBASE').AsString,0));
  Result.Esforco:=EsforcoDeTexto(San(Req.ContentFields.Field('ESFORCO').AsString,3));
  if Result.Provedor<>ipAnthropic then
  Result.Esforco:=''; //o combo de esforco so vale para a Anthropic.

  N:=SoNumeros(Req.ContentFields.Field('MAXLINHAS').AsString);
  if N>0 then Result.MaxLinhas:=N else Result.MaxLinhas:=500;
  N:=SoNumeros(Req.ContentFields.Field('TEMPOIA').AsString);
  if N>0 then Result.TimeoutSeg:=N else Result.TimeoutSeg:=180;
  N:=SoNumeros(Req.ContentFields.Field('TEMPOSQL').AsString);
  if N>0 then Result.TimeoutSQLSeg:=N else Result.TimeoutSQLSeg:=60;

  //a chave vai como veio (sem o San): e gravada cifrada, por parametro. Vazia apaga a chave.
  Result.ApiKey:=Trim(Req.ContentFields.Field('CHAVEAPI').AsString);
end;

function ValidarExecutar(DM: TDMFirenet; const Cfg: TIAConfig; var SQL: String; const Moeda: TArray<String>; out Erro: String; out Recusado: Boolean): TJSONObject;
//LimparSQL + ValidarSQL + ExecutarConsulta. nil quando o validador (Recusado=True) ou o Firebird recusam.
var Motivo: String;
begin
  Result:=nil;
  Recusado:=False;
  SQL:=LimparSQL(SQL);
  if not ValidarSQL(SQL,Motivo) then
  begin
    Recusado:=True;
    Erro:=Motivo;
    Exit;
  end;
  Result:=ExecutarConsulta(DM,Cfg,SQL,Moeda,Erro);
end;

function TamanhoLote(const Cfg: TIAConfig; JaLidas: Integer): Integer;
//quantas linhas buscar no proximo lote, sem passar de MaxLinhas (TamanhoLote do Firenet).
const LOTE = 200;
begin
  Result:=Cfg.MaxLinhas-JaLidas;
  if Result>LOTE then Result:=LOTE;
  if Result<1 then Result:=1;
end;

function TipoColuna(F: TField; const Moeda: TArray<String>): String;
//tipo para a formatacao no front. "moeda" so nas colunas que a IA marcou (AplicarFormatoMoeda do Firenet).
begin
  case F.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftByte, ftLongWord, ftAutoInc,
    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      if MatchText(F.FieldName,Moeda) then
      Result:='moeda' else
      if F.DataType in [ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftByte, ftLongWord, ftAutoInc] then
      Result:='inteiro' else
      Result:='numero';
    ftDate: Result:='data';
    ftTime: Result:='hora';
    ftDateTime, ftTimeStamp, ftOraTimeStamp, ftTimeStampOffset: Result:='datahora';
  else
    Result:='texto';
  end;
end;

function ValorJSON(F: TField): TJSONValue;
begin
  if F.IsNull then
  Exit(TJSONNull.Create);
  case F.DataType of
    ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftByte, ftLongWord, ftAutoInc:
      Result:=TJSONNumber.Create(F.AsLargeInt);
    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle:
      Result:=TJSONNumber.Create(F.AsFloat);
    ftBoolean:
      Result:=TJSONBool.Create(F.AsBoolean);
    ftDate:
      Result:=TJSONString.Create(FormatDateTime('yyyy-mm-dd',F.AsDateTime));
    ftTime:
      Result:=TJSONString.Create(FormatDateTime('hh:nn:ss',F.AsDateTime));
    ftDateTime, ftTimeStamp, ftOraTimeStamp, ftTimeStampOffset:
      Result:=TJSONString.Create(FormatDateTime('yyyy-mm-dd hh:nn:ss',F.AsDateTime));
    ftBlob, ftGraphic, ftTypedBinary, ftBytes, ftVarBytes, ftStream:
      Result:=TJSONString.Create('(binário)');
  else
    Result:=TJSONString.Create(F.AsString);
  end;
end;

function ExecutarConsulta(DM: TDMFirenet; const Cfg: TIAConfig; const SQL: String; const Moeda: TArray<String>; out Erro: String): TJSONObject;
//GarantirConexao + ExecutarSQL + LerLinhas do FormIasminConsulta: conexao propria na base da empresa, sempre com o
//usuario de leitura (USUARIO_LEITURA/SENHA_LEITURA), transacao read-only, SET STATEMENT TIMEOUT e no maximo MaxLinhas linhas.
//Nao usar FetchOptions.RecsMax: o FireDAC acrescentaria "ROWS n" ao SQL ("Token unknown ROWS").
//Devolve {COLUNAS:[{NOME,TIPO}], LINHAS:[[valores na ordem das colunas]], TOTAL, LIMITADO, MAXLINHAS, TEMPO}
//ou nil, com o erro do Firebird em Erro.
var
  Conexao: TFDConnection;
  Transacao: TFDTransaction;
  Query: TFDQuery;
  Cron: TStopwatch;
  Colunas, Linhas, Linha: TJSONArray;
  Coluna: TJSONObject;
  I: Integer;
begin
  Result:=nil;
  Erro:='';
  Conexao:=TFDConnection.Create(nil);
  Transacao:=TFDTransaction.Create(nil);
  Query:=TFDQuery.Create(nil);
  try
    Conexao.LoginPrompt:=False;
    Conexao.Params.Assign(DM.FDConnection1.Params); //base da empresa (SetarBancoEmpresa).
    Conexao.Params.UserName:=USUARIO_LEITURA;
    Conexao.Params.Password:=SENHA_LEITURA;
    Transacao.Connection:=Conexao;
    Transacao.Options.ReadOnly:=True;
    Transacao.Options.Isolation:=xiReadCommitted;
    Conexao.Transaction:=Transacao;

    Query.Connection:=Conexao;
    Query.Transaction:=Transacao;
    Query.UpdateOptions.ReadOnly:=True;
    Query.FetchOptions.Mode:=fmManual;
    Query.FetchOptions.RecsMax:=-1;
    Query.ResourceOptions.ParamCreate:=False; //":" dentro do SQL nao vira parametro.
    Query.ResourceOptions.MacroCreate:=False;
    Query.ResourceOptions.MacroExpand:=False;
    Query.SQL.Text:=SQL;

    //sem o usuario de leitura nao ha consulta: o erro sobe para a requisicao (nao e erro do SQL, a IA nao corrige).
    try
      Conexao.Connected:=True;
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar com o usuário '+USUARIO_LEITURA+'. Use "Criar usuário de leitura" na configuração da IA. '+ex.Message);
    end;

    Cron:=TStopwatch.StartNew;
    try
      try
        //Firebird 4: aborta consultas que passarem do tempo limite.
        Conexao.ExecSQL(Format('SET STATEMENT TIMEOUT %d SECOND',[Cfg.TimeoutSQLSeg]));
      except
        //servidor anterior ao FB4: segue sem o limite.
      end;
      Query.FetchOptions.RowsetSize:=TamanhoLote(Cfg,0);
      Query.Open;
      while not Query.SourceEOF and (Query.RecordCount<Cfg.MaxLinhas) do
      begin
        Query.FetchOptions.RowsetSize:=TamanhoLote(Cfg,Query.RecordCount);
        if Query.GetNextPacket=0 then
        Break;
      end;
    except on ex:Exception do
      begin
        Erro:=ex.Message;
        Exit;
      end;
    end;

    Colunas:=TJSONArray.Create;
    for I:=0 to Query.FieldCount-1 do
    begin
      Coluna:=TJSONObject.Create;
      Coluna.AddPair('NOME',Query.Fields[I].FieldName);
      Coluna.AddPair('TIPO',TipoColuna(Query.Fields[I],Moeda));
      Colunas.AddElement(Coluna);
    end;

    Linhas:=TJSONArray.Create;
    Query.First;
    while not Query.Eof do
    begin
      Linha:=TJSONArray.Create;
      for I:=0 to Query.FieldCount-1 do
      Linha.AddElement(ValorJSON(Query.Fields[I]));
      Linhas.AddElement(Linha);
      Query.Next;
    end;

    Result:=TJSONObject.Create;
    Result.AddPair('COLUNAS',Colunas);
    Result.AddPair('LINHAS',Linhas);
    Result.AddPair('TOTAL',TJSONNumber.Create(Query.RecordCount));
    Result.AddPair('LIMITADO',IfThen(not Query.SourceEOF,'S','N')); //ha mais linhas no banco alem do limite.
    Result.AddPair('MAXLINHAS',TJSONNumber.Create(Cfg.MaxLinhas));
    Result.AddPair('TEMPO',FormatFloat('0.0',Cron.ElapsedMilliseconds/1000));

    Query.Close;
  finally
    FreeAndNil(Query);
    FreeAndNil(Transacao);
    FreeAndNil(Conexao);
  end;
end;

end.
