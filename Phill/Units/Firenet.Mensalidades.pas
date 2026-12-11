//Atualizacoes:
//2026.12.01 - Criada a partir do FormMensalidades do Firenet: cadastro das mensalidades e os 2 relatorios do MensalidadesRel (rel01/rel02, MensalidadesFast). Gerar contas a receber/boletos fica para depois.
//2026.12.01 - op alterarstatus (ativar/inativar pela listagem), registrada no controle de acessos.
//2026.12.01 - op previsualizar: PreVisualizar1Click do FormMensalidadesGerar do Firenet (mensalidades do mes/ano a gerar, sem gravar).
//2026.12.01 - op gerar: Gerar1Click/GerarMensalidades1Click do FormMensalidadesGerar (contas a receber e, opcionalmente, os boletos).
//2026.12.01 - gerar: nao gera de novo se ja existir conta a receber do cliente com a mesma receita, vencimento e valor.
//2026.12.01 - gerar: o vendedor da conta a receber e o do cliente (CLI_VENDEDOR); a tela nao pede mais o vendedor.
//2026.12.02 - Gerar: vendedor da conta a receber = o do usuario logado (USE_VENDEDOR), como no Firenet; sem ele, o do cliente.
//2026.12.08 - Gerar: a conta a receber grava o REE_REPRESENTANTE com o mesmo vendedor do REE_VENDEDOR.
//2026.12.08 - Gerar: a trava contra gerar duas vezes compara tambem a descricao (com a descricao diferente, gera).
unit Firenet.Mensalidades;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AlterarStatus(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function PreVisualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Gerar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;

const
  PrefixLog='FIRENET.MENSALIDADES: ';
  Campos='MNS_CODIGO, MNS_DESCRICAO, MNS_CLIENTE, CLI_NOME, MNS_PERIODO, MNS_VENCIMENTO, MNS_VALOR, MNS_STATUS, MNS_TIPODOCTO, MNS_DTATUALIZACAO, MNS_USUARIO';
  //itens do DBComboBox3 do FormMensalidades (MNS_PERIODO).
  Periodos: array[0..12] of String = ('MENSAL','JANEIRO','FEVEREIRO','MARCO','ABRIL','MAIO','JUNHO','JULHO','AGOSTO','SETEMBRO','OUTUBRO','NOVEMBRO','DEZEMBRO');

implementation
uses Data.DB, Acessos, Funcoes, MensalidadesFast, FireDAC.Comp.Client, frxClass, System.StrUtils, System.DateUtils, BoletosComum, FuncoesFirenet;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; const Apelido: String); forward;
procedure AbrirMensalidade(DM: TDMFirenet; Codigo: Integer); forward;
function GerarReceber(DM: TDMFirenet; Mensalidade: Integer; const Descricao: String; Vencimento: TDateTime; Valor: Extended;
  VendedorUsu: Integer; const Apelido: String; out Nome: String): Integer; forward;
function JTextoItem(Item: TJSONObject; const Nome: String): String; forward;
function JValorItem(Item: TJSONObject; const Nome: String): Extended; forward;
function JDataItem(Item: TJSONObject; const Nome: String): TDateTime; forward;
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/mensalidades', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar.
  RegistrarFuncao('firenet/mensalidades','visualizar','Mensalidades','Visualizar');
  RegistrarFuncao('firenet/mensalidades','atualizar', 'Mensalidades','Editar');
  RegistrarFuncao('firenet/mensalidades','inserir',   'Mensalidades','Incluir');
  RegistrarFuncao('firenet/mensalidades','excluir',   'Mensalidades','Excluir');
  RegistrarFuncao('firenet/mensalidades','alterarstatus','Mensalidades','Ativar/inativar');
  RegistrarFuncao('firenet/mensalidades','previsualizar','Mensalidades','Gerar contas a receber (pré-visualizar)');
  RegistrarFuncao('firenet/mensalidades','gerar',    'Mensalidades','Gerar contas a receber e boletos');
  RegistrarFuncao('firenet/mensalidades','rel01',     'Mensalidades','Relatório de mensalidades por receita');
  RegistrarFuncao('firenet/mensalidades','rel02',     'Mensalidades','Relatório de mensalidades por período');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
  NumRel: Integer;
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

      //relatorios: so rel01..rel02 exatos (cada um e uma funcao no controle de acessos).
      NumRel:=StrToIntDef(Copy(Operacao,4,2),0);
      if (NumRel<1) or (NumRel>2) or (Operacao<>Format('rel%.2d',[NumRel])) then NumRel:=0;

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
      if Operacao='alterarstatus' then Res.Send( AlterarStatus(DM,Req) ).Status(200) else
      if Operacao='previsualizar' then Res.Send( PreVisualizar(DM,Req) ).Status(200) else
      if Operacao='gerar'      then Res.Send( Gerar(DM,Req)      ).Status(200) else
      if NumRel>0 then Res.Send( Relatorio(DM,Req,NumRel) ).Status(200) else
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

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Pagina, Registros, Skip, MNS_CODIGO, MNS_CLIENTE: Integer;
  Where, MNS_DESCRICAO, CLI_NOME, MNS_STATUS: String;
  Ret: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    MNS_CODIGO   :=SoNumeros(Req.ContentFields.Field('MNS_CODIGO').AsString);
    MNS_CLIENTE  :=SoNumeros(Req.ContentFields.Field('MNS_CLIENTE').AsString);
    MNS_DESCRICAO:=San(Req.ContentFields.Field('MNS_DESCRICAO').AsString);
    CLI_NOME     :=San(Req.ContentFields.Field('CLI_NOME').AsString);
    MNS_STATUS   :=San(Req.ContentFields.Field('MNS_STATUS').AsString,3);

    Where:='';
    if MNS_CODIGO<>0     then Where:=Where+' and MNS_CODIGO='+MNS_CODIGO.ToString;
    if MNS_CLIENTE<>0    then Where:=Where+' and MNS_CLIENTE='+MNS_CLIENTE.ToString;
    if MNS_DESCRICAO<>'' then Where:=Where+' and MNS_DESCRICAO like '+QuotedStr(MNS_DESCRICAO+'%');
    if CLI_NOME<>''      then Where:=Where+' and CLI_NOME like '+QuotedStr(CLI_NOME+'%');
    if MNS_STATUS<>''    then Where:=Where+' and MNS_STATUS='+QuotedStr(Copy(MNS_STATUS,1,1));

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+MNS_CODIGO.ToString+', CLIENTE: '+MNS_CLIENTE.ToString+
      ', DESCRICAO: '+MNS_DESCRICAO+', NOME: '+CLI_NOME+', STATUS: '+MNS_STATUS);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from MENSALIDADES '+
      'left join CLIENTES on MNS_CLIENTE=CLI_CODIGO where 1=1 '+Where+' order by CLI_NOME, MNS_CODIGO');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Ret:=TJSONObject.Create;
    Ret.AddPair('erro','N');
    Ret.AddPair('rpp',FormMain.Edit2.Text);
    Ret.AddPair('contador',DM.Query1.RecordCount);
    Ret.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Ret;

    DM.Query1.Close;
  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var MNS_CODIGO: Integer;
begin
  try
    MNS_CODIGO:=SoNumeros(Req.ContentFields.Field('MNS_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+MNS_CODIGO.ToString);

    AbrirMensalidade(DM,MNS_CODIGO);
    Result:=RetornoOK(DM.TBMensalidades.ToJSONObject);
    DM.TBMensalidades.Close;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  MNS_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    MNS_CODIGO:=SoNumeros(Req.ContentFields.Field('MNS_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+MNS_CODIGO.ToString);

    AbrirMensalidade(DM,MNS_CODIGO);
    DM.TBMensalidades.Edit;
    GravarCampos(DM,Req,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBMensalidades.Post;

    //reabre para devolver os nomes do cliente, da conta e da receita (joins).
    AbrirMensalidade(DM,MNS_CODIGO);
    Result:=RetornoOK(DM.TBMensalidades.ToJSONObject);
    DM.TBMensalidades.Close;

  except on ex:Exception do
    begin
      if DM.TBMensalidades.State in [dsInsert, dsEdit] then DM.TBMensalidades.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  MNS_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBMensalidades.Close;
    DM.TBMensalidades.ParamByName('codigo').AsInteger:=-1;
    DM.TBMensalidades.Open;
    DM.TBMensalidades.Insert;
    //padroes do AfterInsert da TBMensalidades do Firenet (DataMod2); os digitados vem no GravarCampos.
    DM.TBMensalidadesMNS_DTCADASTRO.Value:=Date;
    DM.TBMensalidadesMNS_HRCADASTRO.Value:=Time;
    DM.TBMensalidadesMNS_PERIODO.Value:='MENSAL';
    DM.TBMensalidadesMNS_STATUS.Value:='A';
    DM.TBMensalidadesMNS_TIPODOCTO.Value:='BOLETO';
    DM.TBMensalidadesMNS_VALOR.Value:=0;
    DM.TBMensalidadesMNS_VENCIMENTO.Value:=10;
    GravarCampos(DM,Req,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBMensalidades.Post; //o codigo vem do GEN_MENSALIDADES (InsertSQL do UPMensalidades, com RETURNING).
    MNS_CODIGO:=DM.TBMensalidadesMNS_CODIGO.Value;

    AbrirMensalidade(DM,MNS_CODIGO);
    Result:=RetornoOK(DM.TBMensalidades.ToJSONObject);
    DM.TBMensalidades.Close;

  except on ex:exception do
    begin
      if DM.TBMensalidades.State in [dsInsert, dsEdit] then DM.TBMensalidades.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var MNS_CODIGO: Integer;
begin
  try
    MNS_CODIGO:=SoNumeros(Req.ContentFields.Field('MNS_CODIGO').AsString);
    if MNS_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+MNS_CODIGO.ToString);

    AbrirMensalidade(DM,MNS_CODIGO);
    DM.TBMensalidades.Delete;

    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var MNS_CODIGO: Integer;
begin
  try
    MNS_CODIGO:=SoNumeros(Req.ContentFields.Field('MNS_CODIGO').AsString);
    if MNS_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+MNS_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select MNS_CODIGO, MNS_DESCRICAO, MNS_CLIENTE, CLI_NOME, MNS_VALOR, MNS_STATUS from MENSALIDADES '+
      'left join CLIENTES on MNS_CLIENTE=CLI_CODIGO where MNS_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=MNS_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function AlterarStatus(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ativa/inativa a mensalidade direto da listagem (PettSwitch na coluna Status do Angus).
var
  Usuario: TJSONObject;
  MNS_CODIGO: Integer;
  MNS_STATUS: String;
begin
  Usuario:=nil;
  try
    MNS_CODIGO:=SoNumeros(Req.ContentFields.Field('MNS_CODIGO').AsString);
    MNS_STATUS:=San(Req.ContentFields.Field('MNS_STATUS').AsString,3);
    if MNS_CODIGO=0 then
    raise Exception.Create('Código não informado');
    if (MNS_STATUS<>'A') and (MNS_STATUS<>'I') then
    raise Exception.Create('Status inválido (A=Ativo, I=Inativo).');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(alterarstatus) '+MNS_CODIGO.ToString+' '+MNS_STATUS);

    AbrirMensalidade(DM,MNS_CODIGO);
    DM.TBMensalidades.Edit;
    DM.TBMensalidadesMNS_STATUS.Value:=MNS_STATUS;
    DM.TBMensalidadesMNS_DTATUALIZACAO.Value:=Date;
    DM.TBMensalidadesMNS_HRATUALIZACAO.Value:=Time;
    DM.TBMensalidadesMNS_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBMensalidades.Post;

    Result:=RetornoOK(DM.TBMensalidades.ToJSONObject);
    DM.TBMensalidades.Close;

  except on ex:Exception do
    begin
      if DM.TBMensalidades.State in [dsInsert, dsEdit] then DM.TBMensalidades.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

//###### RELATORIOS #######
//rel01..rel02: os relatorios do MensalidadesRel do Firenet, na mesma ordem e com o mesmo SQL (PngBitBtn1Click).
//O periodo vale para a data de cadastro da mensalidade (MNS_DTCADASTRO), como no Firenet.
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
var
  Usuario: TJSONObject;
  FormMensalidadesFast: TFormMensalidadesFast;
  QY: TFDQuery;
  Rel: TfrxReport;
  DataInicial, DataFinal: TDate;
  MNS_STATUS, MNS_PERIODO, CLI_NOME, CON_NOME, REC_DESCRICAO, Where, Ordem, CasePeriodo: String;
  MNS_CLIENTE, MNS_CONTA, MNS_RECEITA, i: Integer;

  procedure V(const Nome, Valor: String);
  begin
    Rel.Variables[Nome]:=QuotedStr(Valor);
  end;

begin
  Usuario:=nil;
  FormMensalidadesFast:=nil;
  try
    {$REGION 'Variaveis'}
    DataInicial  :=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal    :=Req.ContentFields.Field('datafinal').AsDate;
    MNS_STATUS   :=San(Req.ContentFields.Field('MNS_STATUS').AsString);
    MNS_PERIODO  :=San(Req.ContentFields.Field('MNS_PERIODO').AsString);
    MNS_CLIENTE  :=SoNumeros(Req.ContentFields.Field('MNS_CLIENTE').AsString);
    MNS_CONTA    :=SoNumeros(Req.ContentFields.Field('MNS_CONTA').AsString);
    MNS_RECEITA  :=SoNumeros(Req.ContentFields.Field('MNS_RECEITA').AsString);
    CLI_NOME     :=San(Req.ContentFields.Field('CLI_NOME').AsString);
    CON_NOME     :=San(Req.ContentFields.Field('CON_NOME').AsString);
    REC_DESCRICAO:=San(Req.ContentFields.Field('REC_DESCRICAO').AsString);

    if MNS_STATUS=''  then MNS_STATUS:='TODAS';
    if MNS_PERIODO='' then MNS_PERIODO:='TODOS';
    if (MNS_PERIODO<>'TODOS') and (IndexStr(MNS_PERIODO,Periodos)<0) then
    raise Exception.Create('Período inválido.');

    Where:='';
    if MNS_STATUS='ATIVAS'    then Where:=Where+' and MNS_STATUS='+QuotedStr('A') else
    if MNS_STATUS='INATIVAS'  then Where:=Where+' and MNS_STATUS='+QuotedStr('I');
    if MNS_PERIODO<>'TODOS'   then Where:=Where+' and MNS_PERIODO='+QuotedStr(MNS_PERIODO);
    if MNS_CLIENTE<>0         then Where:=Where+' and MNS_CLIENTE='+MNS_CLIENTE.ToString;
    if MNS_CONTA<>0           then Where:=Where+' and MNS_CONTA='+MNS_CONTA.ToString;
    if MNS_RECEITA<>0         then Where:=Where+' and MNS_RECEITA='+MNS_RECEITA.ToString;
    {$ENDREGION}

    FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+')');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    //o rel02 ordena pelo mes do periodo (MENSAL primeiro).
    CasePeriodo:='';
    Ordem:='REC_DESCRICAO, CLI_NOME';
    if Numero=2 then
    begin
      CasePeriodo:=', case MNS_PERIODO '+
        'when ''MENSAL'' then 0 when ''JANEIRO'' then 1 when ''FEVEREIRO'' then 2 when ''MARCO'' then 3 '+
        'when ''ABRIL'' then 4 when ''MAIO'' then 5 when ''JUNHO'' then 6 when ''JULHO'' then 7 '+
        'when ''AGOSTO'' then 8 when ''SETEMBRO'' then 9 when ''OUTUBRO'' then 10 when ''NOVEMBRO'' then 11 '+
        'when ''DEZEMBRO'' then 12 end as PERIODO';
      Ordem:='PERIODO, CLI_NOME';
    end;

    FormMensalidadesFast:=TFormMensalidadesFast.Create(nil);
    try
      //conexao da requisicao em todas as queries e transacoes do form: a do .dfm aponta para o DM de projeto,
      //que pode ser de outra empresa.
      for i:=0 to FormMensalidadesFast.ComponentCount-1 do
        if FormMensalidadesFast.Components[i] is TFDQuery then TFDQuery(FormMensalidadesFast.Components[i]).Connection:=DM.FDConnection1 else
        if FormMensalidadesFast.Components[i] is TFDTransaction then TFDTransaction(FormMensalidadesFast.Components[i]).Connection:=DM.FDConnection1;

      QY :=FormMensalidadesFast.FindComponent('QY'+Format('%.2d',[Numero])) as TFDQuery;
      Rel:=FormMensalidadesFast.FindComponent('frxReport'+Numero.ToString) as TfrxReport;
      QY.Close;
      QY.SQL.Clear;
      QY.SQL.Add(
        'select MNS_CLIENTE, MNS_CODIGO, MNS_CONTA, MNS_DESCRICAO, MNS_DTATUALIZACAO, MNS_PERIODO, MNS_RECEITA, MNS_STATUS, MNS_TIPODOCTO, '+
        'MNS_VALOR, MNS_VENCIMENTO, CLI_NOME, CON_NOME, REC_DESCRICAO'+CasePeriodo+' from MENSALIDADES '+
        'left join CLIENTES on MNS_CLIENTE=CLI_CODIGO '+
        'left join CONTAS on MNS_CONTA=CON_CODIGO '+
        'left join RECEITAS on MNS_RECEITA=REC_CODIGO '+
        'where (MNS_DTCADASTRO between :datainicial and :datafinal) '+Where+' order by '+Ordem);
      QY.ParamByName('datainicial').AsDate:=DataInicial;
      QY.ParamByName('datafinal').AsDate:=DataFinal;
      QY.Open;

      case Numero of
        01: V('TITULO','Mensalidades por receita.');
        02: V('TITULO','Mensalidades por período.');
      end;
      CarregarLogoSVGFast(DM,Rel);
      V('USUARIO',Usuario.GetValue<String>('USU_APELIDO'));
      V('HEADER1',DM.TBEmpresaEMP_NOME.Value);
      V('HEADER2',DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      V('HEADER3',DM.TBEmpresaEMP_CNPJ.Value);
      V('DATAINICIAL',DateToStr(DataInicial));
      V('DATAFINAL',DateToStr(DataFinal));
      V('MNS_PERIODO',MNS_PERIODO);
      V('MNS_STATUS',MNS_STATUS);
      V('CLI_CODIGO',IfThen(MNS_CLIENTE<>0,MNS_CLIENTE.ToString,''));
      V('CLI_NOME',CLI_NOME);
      V('CON_CODIGO',IfThen(MNS_CONTA<>0,MNS_CONTA.ToString,''));
      V('CON_NOME',CON_NOME);
      V('REC_CODIGO',IfThen(MNS_RECEITA<>0,MNS_RECEITA.ToString,''));
      V('REC_DESCRICAO',REC_DESCRICAO);

      Result:=RetornoOK(TJSONString.Create(ExportarRelatorioBase64(Rel,FormMensalidadesFast.frxPDFExport1)));
    finally
      FreeAndNil(FormMensalidadesFast);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function PreVisualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//PreVisualizar1Click do FormMensalidadesGerar do Firenet: monta as mensalidades ativas do mes/ano (periodo MENSAL ou o do mes),
//com |MES| e |ANO| trocados na descricao e o vencimento no dia da mensalidade. Nao grava nada.
//MES (1 a 12), ANO e DIAUTIL (S/N: nao gerar vencimento em fim de semana; sabado e domingo passam para segunda).
var
  Mes, Ano, Dia, Contador: Integer;
  DiaUtil: Boolean;
  Periodo, Descricao: String;
  Vencimento: TDateTime;
  Total: Currency;
  TotalJSON: Double;
  Lista: TJSONArray;
  Item: TJSONObject;
begin
  Lista:=nil;
  try
    Mes    :=SoNumeros(Req.ContentFields.Field('MES').AsString);
    Ano    :=SoNumeros(Req.ContentFields.Field('ANO').AsString);
    DiaUtil:=San(Req.ContentFields.Field('DIAUTIL').AsString,3)<>'N';

    if (Mes<1) or (Mes>12) then
    raise Exception.Create('Informe o mês (1 a 12).');
    if (Ano<2000) or (Ano>2100) then
    raise Exception.Create('Informe o ano.');
    Periodo:=Periodos[Mes]; //Periodos[0] = MENSAL; 1 = JANEIRO ... 12 = DEZEMBRO.

    FormMain.Logar(PrefixLog+'(previsualizar) '+Format('%.2d/%d',[Mes,Ano])+', DIAUTIL: '+IfThen(DiaUtil,'S','N'));

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    //no Firenet o SQL ordena por CLI_NOME desc, mas o Insert no ClientDataSet entra antes do registro atual e inverte a ordem:
    //a tela mostra os clientes em ordem crescente. Aqui o SQL ja vem na ordem da tela.
    DM.Query1.SQL.Add(
      'select MNS_CODIGO, MNS_CLIENTE, MNS_CONTA, MNS_DESCRICAO, '+
      'MNS_RECEITA, MNS_TIPODOCTO, MNS_VALOR, MNS_VENCIMENTO, '+
      'MNS_PERIODO, CLI_NOME, CON_NOME, REC_DESCRICAO '+
      'from MENSALIDADES '+
      'left join CLIENTES on MNS_CLIENTE=CLI_CODIGO '+
      'left join CONTAS on MNS_CONTA=CON_CODIGO '+
      'left join RECEITAS on MNS_RECEITA=REC_CODIGO '+
      'where MNS_STATUS=''A'' and (MNS_PERIODO=''MENSAL'' or MNS_PERIODO=:periodo) order by CLI_NOME, MNS_CODIGO');
    DM.Query1.ParamByName('periodo').AsString:=Periodo;
    DM.Query1.Open;

    Lista:=TJSONArray.Create;
    Total:=0;
    Contador:=0;
    while not DM.Query1.Eof do
    begin
      Inc(Contador);
      Descricao:=DM.Query1.FieldByName('MNS_DESCRICAO').AsString;
      Descricao:=StringReplace(Descricao,'|MES|',Format('%.2d',[Mes]),[rfReplaceAll]);
      Descricao:=StringReplace(Descricao,'|ANO|',Ano.ToString,[rfReplaceAll]);

      //o dia que esta na mensalidade + mes e ano informados. O cadastro so aceita 1 a 28, mas a base pode ter dias antigos.
      Dia:=DM.Query1.FieldByName('MNS_VENCIMENTO').AsInteger;
      if not TryEncodeDate(Ano,Mes,Dia,Vencimento) then
      raise Exception.Create('A mensalidade '+DM.Query1.FieldByName('MNS_CODIGO').AsString+' ('+DM.Query1.FieldByName('CLI_NOME').AsString+
        ') tem o dia de vencimento '+Dia.ToString+', que não existe em '+Format('%.2d/%d',[Mes,Ano])+'.');
      //no Firenet o dia era somado ao texto da data (dia 28 num sabado de fevereiro virava 30/02 e dava erro);
      //aqui soma na data, e o vencimento passa para o mes seguinte.
      if DiaUtil then
      begin
        if DayOfWeek(Vencimento)=1 then Vencimento:=Vencimento+1 else //domingo.
        if DayOfWeek(Vencimento)=7 then Vencimento:=Vencimento+2;     //sabado.
      end;

      Item:=TJSONObject.Create;
      Lista.AddElement(Item);
      Item.AddPair('MNS_SEQUENCIA',TJSONNumber.Create(Contador));
      Item.AddPair('MNS_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('MNS_CODIGO').AsInteger));
      Item.AddPair('MNS_CLIENTE',TJSONNumber.Create(DM.Query1.FieldByName('MNS_CLIENTE').AsInteger));
      Item.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
      Item.AddPair('MNS_DESCRICAO',Descricao);
      Item.AddPair('MNS_CONTA',TJSONNumber.Create(DM.Query1.FieldByName('MNS_CONTA').AsInteger));
      Item.AddPair('CON_NOME',DM.Query1.FieldByName('CON_NOME').AsString);
      Item.AddPair('MNS_RECEITA',TJSONNumber.Create(DM.Query1.FieldByName('MNS_RECEITA').AsInteger));
      Item.AddPair('REC_DESCRICAO',DM.Query1.FieldByName('REC_DESCRICAO').AsString);
      Item.AddPair('MNS_TIPODOCTO',DM.Query1.FieldByName('MNS_TIPODOCTO').AsString);
      Item.AddPair('MNS_VENCIMENTO',FormatDateTime('yyyy-mm-dd',Vencimento));
      Item.AddPair('MNS_VALOR',TJSONNumber.Create(DM.Query1.FieldByName('MNS_VALOR').AsFloat));
      Total:=Total+DM.Query1.FieldByName('MNS_VALOR').AsCurrency;

      DM.Query1.Next;
    end;
    DM.Query1.Close;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('contador',TJSONNumber.Create(Contador));
    TotalJSON:=Total; //Currency -> Double (o TJSONNumber.Create nao tem overload de Currency).
    Result.AddPair('TOTAL',TJSONNumber.Create(TotalJSON));
    Result.AddPair('msg',Lista);
    Lista:=nil;

  except on ex:Exception do
    begin
      FreeAndNil(Lista);
      FormMain.Logar(PrefixLog+'(previsualizar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Gerar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//Gerar1Click (uma) e GerarMensalidades1Click (todas) do FormMensalidadesGerar do Firenet: para cada mensalidade da
//pre-visualizacao, cria a conta a receber e, com BOLETO=S, o boleto (CriarBoleto do Firenet).
//MENSALIDADES: array JSON com MNS_CODIGO, MNS_DESCRICAO, MNS_VENCIMENTO (aaaa-mm-dd) e MNS_VALOR, que o usuario pode ter
//alterado na tela (como no grid do Firenet); cliente, conta, receita e tipo de documento vem do cadastro da mensalidade.
//Vendedor da conta a receber: o do usuario logado (USE_VENDEDOR), como no Firenet; sem ele, o do cliente.
//Cada mensalidade e independente: um erro numa nao impede as outras, e o resultado de cada uma volta no msg.
var
  Usuario, Item, Resultado: TJSONObject;
  Lista: TJSONValue;
  Apelido, Descricao, Situacao, Mensagem, Nome: String;
  Codigo, Receber, Boleto, Geradas, i, VendedorUsu: Integer;
  ComBoleto: Boolean;
  Vencimento: TDateTime;
  Valor: Extended;
  Resultados: TJSONArray;
begin
  Usuario:=nil;
  Lista:=nil;
  Resultados:=nil;
  try
    ComBoleto:=San(Req.ContentFields.Field('BOLETO').AsString,3)='S';
    Lista:=TJSONObject.ParseJSONValue(Req.ContentFields.Field('MENSALIDADES').AsString);
    if not (Lista is TJSONArray) or (TJSONArray(Lista).Count=0) then
    raise Exception.Create('Nenhuma mensalidade para gerar. Utilize a função pré-visualizar antes.');

    Usuario:=GetUserFromToken(Req);
    Apelido:=Usuario.GetValue<String>('USU_APELIDO');
    VendedorUsu:=VendedorUsuario(DM,Req);

    FormMain.Logar(PrefixLog+'(gerar) '+TJSONArray(Lista).Count.ToString+' mensalidade(s), BOLETO: '+IfThen(ComBoleto,'S','N'));

    Resultados:=TJSONArray.Create;
    Geradas:=0;
    for i:=0 to TJSONArray(Lista).Count-1 do
    begin
      Codigo:=0;
      Receber:=0;
      Boleto:=0;
      Nome:='';
      try
        if not (TJSONArray(Lista).Items[i] is TJSONObject) then
        raise Exception.Create('Mensalidade inválida.');
        Item:=TJSONObject(TJSONArray(Lista).Items[i]);
        Codigo    :=SoNumeros(JTextoItem(Item,'MNS_CODIGO'));
        Descricao :=AnsiUpperCase(San(JTextoItem(Item,'MNS_DESCRICAO')));
        Vencimento:=JDataItem(Item,'MNS_VENCIMENTO');
        Valor     :=JValorItem(Item,'MNS_VALOR');

        Receber:=GerarReceber(DM,Codigo,Descricao,Vencimento,Valor,VendedorUsu,Apelido,Nome);
        if ComBoleto then
        Boleto:=CriarBoletoReceber(DM,Receber,Apelido);

        Inc(Geradas);
        Situacao:='OK';
        if ComBoleto then
        Mensagem:='Gerada a conta a receber '+Receber.ToString+' e o boleto '+Boleto.ToString+'.' else
        Mensagem:='Gerada a conta a receber '+Receber.ToString+'.';
      except on ex:Exception do
        begin
          Situacao:='ERRO';
          if Receber<>0 then
          Mensagem:='A conta a receber '+Receber.ToString+' foi gerada, mas o boleto não: '+ex.Message else
          Mensagem:=ex.Message;
        end;
      end;
      FormMain.Logar(PrefixLog+'(gerar) mensalidade '+Codigo.ToString+': '+Situacao+' - '+Mensagem);

      Resultado:=TJSONObject.Create;
      Resultados.AddElement(Resultado);
      Resultado.AddPair('MNS_CODIGO',TJSONNumber.Create(Codigo));
      Resultado.AddPair('CLI_NOME',Nome);
      Resultado.AddPair('SITUACAO',Situacao);
      Resultado.AddPair('MENSAGEM',Mensagem);
      Resultado.AddPair('REE_CODIGO',TJSONNumber.Create(Receber));
      Resultado.AddPair('BOL_CODIGO',TJSONNumber.Create(Boleto));
    end;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('contador',TJSONNumber.Create(Geradas));
    Result.AddPair('msg',Resultados);
    Resultados:=nil;

  except on ex:Exception do
    begin
      FreeAndNil(Resultados);
      FormMain.Logar(PrefixLog+'(gerar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Lista);
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

//###### AUXILIARES #######

function GerarReceber(DM: TDMFirenet; Mensalidade: Integer; const Descricao: String; Vencimento: TDateTime; Valor: Extended;
  VendedorUsu: Integer; const Apelido: String; out Nome: String): Integer;
//conta a receber da mensalidade (inicio do CriarBoleto do FormMensalidadesGerar), com os padroes do AfterInsert e do BeforePost
//da TBReceber do DataMod do Firenet. Devolve o REE_CODIGO; Nome = nome do cliente (para o resultado).
//Vendedor = VendedorUsu (o do usuario logado) ou, se 0, o do cliente (CLI_VENDEDOR, obrigatorio no cadastro).
var
  Cliente, Conta, Receita, Vendedor: Integer;
  TipoDocto: String;
  PorcJuros: Extended;
begin
  Nome:='';
  if Mensalidade=0 then
  raise Exception.Create('Mensalidade não informada.');

  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select MNS_CLIENTE, MNS_CONTA, MNS_RECEITA, MNS_TIPODOCTO, MNS_STATUS, CLI_NOME, CLI_VENDEDOR, CON_MORAJUROS from MENSALIDADES '+
    'left join CLIENTES on MNS_CLIENTE=CLI_CODIGO left join CONTAS on MNS_CONTA=CON_CODIGO where MNS_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Mensalidade;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Mensalidade '+Mensalidade.ToString+' não encontrada.');
  Nome     :=DM.Query1.FieldByName('CLI_NOME').AsString;
  if DM.Query1.FieldByName('MNS_STATUS').AsString<>'A' then
  raise Exception.Create('A mensalidade '+Mensalidade.ToString+' está inativa.');
  Cliente  :=DM.Query1.FieldByName('MNS_CLIENTE').AsInteger;
  Conta    :=DM.Query1.FieldByName('MNS_CONTA').AsInteger;
  Receita  :=DM.Query1.FieldByName('MNS_RECEITA').AsInteger;
  TipoDocto:=DM.Query1.FieldByName('MNS_TIPODOCTO').AsString;
  PorcJuros:=DM.Query1.FieldByName('CON_MORAJUROS').AsExtended;
  Vendedor :=DM.Query1.FieldByName('CLI_VENDEDOR').AsInteger;
  if VendedorUsu<>0 then Vendedor:=VendedorUsu;
  DM.Query1.Close;

  if Descricao='' then
  raise Exception.Create('Informe a descrição.');
  if Valor<=0 then
  raise Exception.Create('O valor deve ser maior que zero.');
  if Vendedor=0 then
  raise Exception.Create('O cliente '+Cliente.ToString+' não tem vendedor no cadastro.');

  //trava contra gerar duas vezes: conta a receber do mesmo cliente, com a mesma receita, o mesmo vencimento, o mesmo valor e a mesma
  //descricao (as canceladas nao contam). Com a descricao diferente, gera. O Firenet nao tinha essa trava.
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select first 1 REE_CODIGO from RECEBER where REE_CLIENTE=:cliente and REE_RECEITA=:receita '+
    'and REE_DTVENCIMENTO=:vencimento and REE_VALOR=:valor and REE_DESCRICAO=:descricao and REE_STATUS<>''C''');
  DM.Query1.ParamByName('cliente').AsInteger:=Cliente;
  DM.Query1.ParamByName('receita').AsInteger:=Receita;
  DM.Query1.ParamByName('vencimento').AsDate:=Vencimento;
  DM.Query1.ParamByName('valor').AsCurrency:=Valor;
  DM.Query1.ParamByName('descricao').AsString:=Descricao;
  DM.Query1.Open;
  if not DM.Query1.IsEmpty then
  raise Exception.Create('Já existe a conta a receber '+DM.Query1.FieldByName('REE_CODIGO').AsString+' do mesmo cliente, com a mesma receita, '+
    'o mesmo vencimento ('+FormatDateTime('dd/mm/yyyy',Vencimento)+'), o mesmo valor e a mesma descrição. A mensalidade não foi gerada de novo.');
  DM.Query1.Close;

  DM.TBReceber.Close;
  DM.TBReceber.ParamByName('codigo').AsInteger:=-1;
  DM.TBReceber.Open;
  DM.TBReceber.Insert;
  try
    if Length(Descricao)>DM.TBReceberREE_DESCRICAO.Size then
    raise Exception.Create('A descrição pode ter até '+DM.TBReceberREE_DESCRICAO.Size.ToString+' caracteres.');
    //AfterInsert da TBReceber do Firenet.
    DM.TBReceberREE_ACRESCIMOPORC.AsExtended:=0;
    DM.TBReceberREE_ACRESCIMOVALOR.AsExtended:=0;
    DM.TBReceberREE_DESCPORC.AsExtended:=0;
    DM.TBReceberREE_DESCVALOR.AsExtended:=0;
    DM.TBReceberREE_DESCPORCVENCIMENTO.AsExtended:=0;
    DM.TBReceberREE_DTCADASTRO.AsDateTime:=Date;
    DM.TBReceberREE_DTEMISSAO.AsDateTime:=Date;
    DM.TBReceberREE_HRCADASTRO.AsDateTime:=Time;
    DM.TBReceberREE_PARCELANUM.Value:=1;
    DM.TBReceberREE_PARCELAQTDE.Value:=1;
    DM.TBReceberREE_STATUS.Value:='A';
    DM.TBReceberREE_VALORACESSORIAS.AsExtended:=0;
    DM.TBReceberREE_VALORPAGO.AsExtended:=0;
    //CriarBoleto do FormMensalidadesGerar.
    DM.TBReceberREE_CLIENTE.Value:=Cliente;
    DM.TBReceberREE_RECEITA.Value:=Receita;
    DM.TBReceberREE_CONTA.Value:=Conta;
    DM.TBReceberREE_DESCRICAO.AsString:=Descricao;
    DM.TBReceberREE_DTVENCIMENTO.AsDateTime:=Vencimento;
    DM.TBReceberREE_DTJUROSAPOS.AsDateTime:=Vencimento+1; //dia seguinte.
    DM.TBReceberREE_PORCJUROS.AsExtended:=PorcJuros;
    DM.TBReceberREE_TIPODOCTO.AsString:=TipoDocto;
    DM.TBReceberREE_VALOR.AsExtended:=Valor;
    DM.TBReceberREE_VENDEDOR.Value:=Vendedor;
    DM.TBReceberREE_REPRESENTANTE.Value:=Vendedor; //o mesmo do vendedor.
    //BeforePost da TBReceber do Firenet.
    DM.TBReceberREE_DTATUALIZACAO.AsDateTime:=Date;
    DM.TBReceberREE_HRATUALIZACAO.AsDateTime:=Time;
    DM.TBReceberREE_USUARIO.AsString:=Apelido;
    if Vencimento<Date then
    DM.TBReceberREE_DIASPRAZO.Value:=0 else
    DM.TBReceberREE_DIASPRAZO.Value:=DaysBetween(Vencimento,Date);
    DM.TBReceber.Post; //o codigo vem do GEN_RECEBER (InsertSQL do UPReceber, com RETURNING).
  except
    if DM.TBReceber.State in [dsInsert, dsEdit] then DM.TBReceber.Cancel;
    raise;
  end;
  Result:=DM.TBReceberREE_CODIGO.Value;
  DM.TBReceber.Close;
end;

function JTextoItem(Item: TJSONObject; const Nome: String): String;
//valor de um campo do JSON como texto (numero ou texto; ausente/nulo = vazio).
var V: TJSONValue;
begin
  V:=Item.GetValue(Nome);
  if (V=nil) or (V is TJSONNull) then Result:='' else
  Result:=V.Value;
end;

function JValorItem(Item: TJSONObject; const Nome: String): Extended;
//numero do JSON (ponto decimal), aceitando tambem texto ("10.50" ou "10,50").
var
  S: String;
  FS: TFormatSettings;
begin
  S:=Trim(JTextoItem(Item,Nome));
  FS:=TFormatSettings.Invariant;
  S:=StringReplace(S,',','.',[rfReplaceAll]);
  if not TryStrToFloat(S,Result,FS) then
  raise Exception.Create('Valor inválido.');
end;

function JDataItem(Item: TJSONObject; const Nome: String): TDateTime;
//data aaaa-mm-dd do JSON.
var S: String;
begin
  S:=Trim(JTextoItem(Item,Nome));
  if (Length(S)<10) or not TryEncodeDate(StrToIntDef(Copy(S,1,4),0),StrToIntDef(Copy(S,6,2),0),StrToIntDef(Copy(S,9,2),0),Result) then
  raise Exception.Create('Data de vencimento inválida.');
end;

procedure AbrirMensalidade(DM: TDMFirenet; Codigo: Integer);
begin
  DM.TBMensalidades.Close;
  DM.TBMensalidades.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBMensalidades.Open;
  if DM.TBMensalidades.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; const Apelido: String);
//campos digitados + auditoria (o BeforePost da TBMensalidades do Firenet), com a TBMensalidades em Insert/Edit.

  procedure Existe(const Tabela, Campo: String; Codigo: Integer; const Rotulo: String);
  begin
    if Codigo=0 then
    raise Exception.Create('Informe '+Rotulo+'.');
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(*) as QTDE from '+Tabela+' where '+Campo+'=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.Open;
    if DM.Query1.FieldByName('QTDE').AsInteger=0 then
    raise Exception.Create(Rotulo+' '+Codigo.ToString+' não encontrado(a).');
    DM.Query1.Close;
  end;

var
  MNS_DESCRICAO, MNS_TIPODOCTO, MNS_PERIODO, MNS_STATUS: String;
  MNS_CLIENTE, MNS_CONTA, MNS_RECEITA, MNS_VENCIMENTO: Integer;
  MNS_VALOR: Extended;
begin
  MNS_DESCRICAO :=AnsiUpperCase(San(Req.ContentFields.Field('MNS_DESCRICAO').AsString)); //CharCase=ecUpperCase no Firenet.
  MNS_CLIENTE   :=SoNumeros(Req.ContentFields.Field('MNS_CLIENTE').AsString);
  MNS_CONTA     :=SoNumeros(Req.ContentFields.Field('MNS_CONTA').AsString);
  MNS_RECEITA   :=SoNumeros(Req.ContentFields.Field('MNS_RECEITA').AsString);
  MNS_TIPODOCTO :=San(Req.ContentFields.Field('MNS_TIPODOCTO').AsString);
  MNS_PERIODO   :=San(Req.ContentFields.Field('MNS_PERIODO').AsString);
  MNS_STATUS    :=San(Req.ContentFields.Field('MNS_STATUS').AsString,3);
  MNS_VENCIMENTO:=SoNumeros(Req.ContentFields.Field('MNS_VENCIMENTO').AsString);
  MNS_VALOR     :=Req.ContentFields.Field('MNS_VALOR').AsExtended;

  if Length(MNS_DESCRICAO)>120 then
  raise Exception.Create('A descrição pode ter até 120 caracteres.');
  //cliente, conta e receita sao NOT NULL e FK na MENSALIDADES.
  Existe('CLIENTES','CLI_CODIGO',MNS_CLIENTE,'o cliente');
  Existe('CONTAS','CON_CODIGO',MNS_CONTA,'a conta');
  Existe('RECEITAS','REC_CODIGO',MNS_RECEITA,'a receita');
  Obrigatorio(MNS_TIPODOCTO,'Tipo Docto');
  if Length(MNS_TIPODOCTO)>20 then
  raise Exception.Create('O tipo de documento pode ter até 20 caracteres.');
  if IndexStr(MNS_PERIODO,Periodos)<0 then
  raise Exception.Create('Período inválido.');
  //dias 1 a 28 (DBComboBox2 do Firenet): existem em todos os meses.
  if (MNS_VENCIMENTO<1) or (MNS_VENCIMENTO>28) then
  raise Exception.Create('O dia de vencimento deve ser de 1 a 28.');
  if (MNS_STATUS<>'A') and (MNS_STATUS<>'I') then
  raise Exception.Create('Status inválido (A=Ativo, I=Inativo).');
  if MNS_VALOR<0 then
  raise Exception.Create('O valor não pode ser negativo.');

  DM.TBMensalidadesMNS_DESCRICAO.Value:=MNS_DESCRICAO;
  DM.TBMensalidadesMNS_CLIENTE.Value:=MNS_CLIENTE;
  DM.TBMensalidadesMNS_CONTA.Value:=MNS_CONTA;
  DM.TBMensalidadesMNS_RECEITA.Value:=MNS_RECEITA;
  DM.TBMensalidadesMNS_TIPODOCTO.Value:=MNS_TIPODOCTO;
  DM.TBMensalidadesMNS_PERIODO.Value:=MNS_PERIODO;
  DM.TBMensalidadesMNS_STATUS.Value:=MNS_STATUS;
  DM.TBMensalidadesMNS_VENCIMENTO.Value:=MNS_VENCIMENTO;
  DM.TBMensalidadesMNS_VALOR.AsExtended:=MNS_VALOR;
  DM.TBMensalidadesMNS_DTATUALIZACAO.Value:=Date;
  DM.TBMensalidadesMNS_HRATUALIZACAO.Value:=Time;
  DM.TBMensalidadesMNS_USUARIO.Value:=Apelido;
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
