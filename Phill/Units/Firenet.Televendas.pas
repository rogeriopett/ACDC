//Atualizacoes:
//2026.11.29 - Criada a partir do FormTeleVendas do Firenet (atendimentos do televendas): listar, visualizar, inserir, atualizar, excluir, baixar, reabrir, transferir, fixar, reagendar, cliente, parametros e ligacoes.
//2026.11.29 - Relatorios do TeleVendasRel do Firenet (rel01..rel06, TeleVendasFast), em PDF base64.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.02 - Vendedor do usuario (USUEMP.USE_VENDEDOR, VendedorUsuario): padrao do atendimento novo (op parametros), do reagendar e
//             das ligacoes; trava do AfterEdit do Firenet: o usuario vendedor so altera, baixa, reabre, transfere e fixa os atendimentos dele.
unit Firenet.Televendas;

interface

uses Horse, System.JSON, System.SysUtils, Data.DB, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Baixar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Reabrir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Transferir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Fixar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Reagendar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function DadosCliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Padroes(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Ligacoes(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;

procedure AbrirAtendimento(DM: TDMFirenet; Codigo: Integer);
function AtendimentoJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
procedure SetDataReq(Req: THorseRequest; Field: TField; const Nome: String);
procedure SetHoraReq(Req: THorseRequest; Field: TField; const Nome: String);
procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest);
procedure CalcularTemperaturaData(DM: TDMFirenet);
function ProximoContato(DM: TDMFirenet): TDate;
function Erro(const Msg: String): TJSONObject;
procedure ConferirTelevenda(DM: TDMFirenet; Req: THorseRequest);

const
  PrefixLog='FIRENET.TELEVENDAS: ';
  Campos='TEV_CODIGO, TEV_CLIENTE, TEV_DATA, TEV_DATAPROX, TEV_HORAPROX, TEV_DESCRICAO, TEV_FIXA, TEV_REAGENDADO, TEV_STATUS, TEV_TEMPERATURA, '+
         'TEV_VENDEDOR, TEV_DTATUALIZACAO, TEV_USUARIO, CLI_NOME, MOT_DESCRICAO, VEN_NOME, VIA_DESCRICAO';

implementation
uses Acessos, Funcoes, FuncoesFirenet, TeleVendasFast, FireDAC.Comp.Client, frxClass, System.StrUtils;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/televendas', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, parametros e ligacoes (leituras).
  RegistrarFuncao('firenet/televendas','visualizar','Televendas','Visualizar');
  RegistrarFuncao('firenet/televendas','atualizar', 'Televendas','Editar');
  RegistrarFuncao('firenet/televendas','inserir',   'Televendas','Incluir');
  RegistrarFuncao('firenet/televendas','excluir',   'Televendas','Excluir');
  RegistrarFuncao('firenet/televendas','baixar',    'Televendas','Baixar atendimento');
  RegistrarFuncao('firenet/televendas','reabrir',   'Televendas','Reabrir atendimento');
  RegistrarFuncao('firenet/televendas','transferir','Televendas','Transferir atendimento para outro televenda');
  RegistrarFuncao('firenet/televendas','fixar',     'Televendas','Fixar atendimento');
  RegistrarFuncao('firenet/televendas','reagendar', 'Televendas','Reagendar contatos atrasados');
  RegistrarFuncao('firenet/televendas','cliente',   'Televendas','Dados do cliente');
  RegistrarFuncao('firenet/televendas','rel01','Televendas','Relatório clientes sem agendamento');
  RegistrarFuncao('firenet/televendas','rel02','Televendas','Relatório clientes nunca agendados');
  RegistrarFuncao('firenet/televendas','rel03','Televendas','Relatório atendimentos por vendedor');
  RegistrarFuncao('firenet/televendas','rel04','Televendas','Relatório atendimentos por vendedor e temperatura');
  RegistrarFuncao('firenet/televendas','rel05','Televendas','Relatório atendimentos por via de contato');
  RegistrarFuncao('firenet/televendas','rel06','Televendas','Relatório estatísticas por período');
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

      //relatorios: so rel01..rel06 exatos (cada um e uma funcao no controle de acessos).
      NumRel:=StrToIntDef(Copy(Operacao,4,2),0);
      if (NumRel<1) or (NumRel>6) or (Operacao<>Format('rel%.2d',[NumRel])) then NumRel:=0;

      if Operacao='listar'     then Res.Send( Listar(DM,Req)       ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req)   ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)    ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)      ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)      ).Status(200) else
      if Operacao='baixar'     then Res.Send( Baixar(DM,Req)       ).Status(200) else
      if Operacao='reabrir'    then Res.Send( Reabrir(DM,Req)      ).Status(200) else
      if Operacao='transferir' then Res.Send( Transferir(DM,Req)   ).Status(200) else
      if Operacao='fixar'      then Res.Send( Fixar(DM,Req)        ).Status(200) else
      if Operacao='reagendar'  then Res.Send( Reagendar(DM,Req)    ).Status(200) else
      if Operacao='cliente'    then Res.Send( DadosCliente(DM,Req) ).Status(200) else
      if Operacao='parametros' then Res.Send( Padroes(DM,Req)      ).Status(200) else
      if Operacao='ligacoes'   then Res.Send( Ligacoes(DM,Req)     ).Status(200) else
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
  Pagina, Registros, Skip, TEV_CODIGO, TEV_CLIENTE, TEV_VENDEDOR: Integer;
  Where, TEV_STATUS, CLI_NOME: String;
  Retorno: TJSONObject;
begin
  try
    Pagina      :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    TEV_CODIGO  :=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    TEV_CLIENTE :=SoNumeros(Req.ContentFields.Field('TEV_CLIENTE').AsString);
    TEV_VENDEDOR:=SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString);
    TEV_STATUS  :=San(Req.ContentFields.Field('TEV_STATUS').AsString);
    CLI_NOME    :=San(Req.ContentFields.Field('CLI_NOME').AsString);

    Where:='';
    if TEV_CODIGO<>0   then Where:=Where+' and TEV_CODIGO='+TEV_CODIGO.ToString;
    if TEV_CLIENTE<>0  then Where:=Where+' and TEV_CLIENTE='+TEV_CLIENTE.ToString;
    if TEV_VENDEDOR<>0 then Where:=Where+' and TEV_VENDEDOR='+TEV_VENDEDOR.ToString;
    if (TEV_STATUS='A') or (TEV_STATUS='B') then Where:=Where+' and TEV_STATUS='+QuotedStr(TEV_STATUS);
    if CLI_NOME<>''    then Where:=Where+' and CLI_NOME like '+QuotedStr(CLI_NOME+'%');
    //periodo pela data do proximo contato (cada data e opcional).
    if Req.ContentFields.Field('datainicial').AsString<>'' then Where:=Where+' and TEV_DATAPROX>=:datainicial';
    if Req.ContentFields.Field('datafinal').AsString<>''   then Where:=Where+' and TEV_DATAPROX<=:datafinal';

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', Cliente: '+TEV_CLIENTE.ToString+', Vendedor: '+TEV_VENDEDOR.ToString+', Status: '+TEV_STATUS+', Nome: '+CLI_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from TELEVENDAS '+
      'left join CLIENTES on TEV_CLIENTE=CLI_CODIGO '+
      'left join MOTIVOS on TEV_MOTIVO=MOT_CODIGO '+
      'left join VENDEDORES on TEV_VENDEDOR=VEN_CODIGO '+
      'left join VIAS on TEV_VIA=VIA_CODIGO '+
      'where 1=1 '+Where+' order by TEV_DATAPROX, TEV_HORAPROX, CLI_NOME');
    if Req.ContentFields.Field('datainicial').AsString<>'' then DM.Query1.ParamByName('datainicial').AsDate:=Req.ContentFields.Field('datainicial').AsDate;
    if Req.ContentFields.Field('datafinal').AsString<>''   then DM.Query1.ParamByName('datafinal').AsDate:=Req.ContentFields.Field('datafinal').AsDate;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Retorno;

    DM.Query1.Close;
  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  TEV_CODIGO: Integer;
begin
  try
    TEV_CODIGO:=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');

    FormMain.Logar(PrefixLog+'(visualizar) '+TEV_CODIGO.ToString);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  TEV_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    TEV_CODIGO:=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');
    Obrigatorio(SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString).ToString,'Vendedor','0');
    Obrigatorio(SoNumeros(Req.ContentFields.Field('TEV_MOTIVO').AsString).ToString,'Motivo','0');
    Obrigatorio(SoNumeros(Req.ContentFields.Field('TEV_VIA').AsString).ToString,'Via de contato','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+TEV_CODIGO.ToString);

    AbrirAtendimento(DM,TEV_CODIGO);
    ConferirTelevenda(DM,Req);
    //igual ao AfterEdit do Firenet.
    if DM.TBTelevendasTEV_STATUS.Value='B' then
    raise Exception.Create('Não é possível alterar um atendimento baixado.');

    DM.AbrirEmpresaParametros;
    DM.TBTelevendas.Edit;
    GravarCampos(DM,Req);
    //a data do atendimento vazia mantem a atual.
    if Req.ContentFields.Field('TEV_DATA').AsString<>'' then
    DM.TBTelevendasTEV_DATA.AsDateTime:=Req.ContentFields.Field('TEV_DATA').AsDate;
    DM.TBTelevendasTEV_DTATUALIZACAO.Value:=Date;
    DM.TBTelevendasTEV_HRATUALIZACAO.Value:=Time;
    DM.TBTelevendasTEV_USUARIO.Value      :=Usuario.GetValue<String>('USU_APELIDO');
    CalcularTemperaturaData(DM);
    DM.TBTelevendas.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  TEV_CLIENTE, TEV_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    TEV_CLIENTE:=SoNumeros(Req.ContentFields.Field('TEV_CLIENTE').AsString);
    Obrigatorio(TEV_CLIENTE.ToString,'Cliente','0');
    Obrigatorio(SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString).ToString,'Vendedor','0');
    Obrigatorio(SoNumeros(Req.ContentFields.Field('TEV_MOTIVO').AsString).ToString,'Motivo','0');
    Obrigatorio(SoNumeros(Req.ContentFields.Field('TEV_VIA').AsString).ToString,'Via de contato','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) Cliente: '+TEV_CLIENTE.ToString);

    DM.AbrirEmpresaParametros;
    AbrirAtendimento(DM,0);
    DM.TBTelevendas.Insert;
    //valores do AfterInsert do Firenet.
    DM.TBTelevendasTEV_CLIENTE.Value      :=TEV_CLIENTE;
    DM.TBTelevendasTEV_DATA.Value         :=Date;
    DM.TBTelevendasTEV_DTCADASTRO.Value   :=Date;
    DM.TBTelevendasTEV_HRCADASTRO.Value   :=Time;
    DM.TBTelevendasTEV_FIXA.Value         :='N';
    DM.TBTelevendasTEV_REAGENDADO.Value   :='N';
    DM.TBTelevendasTEV_STATUS.Value       :='A';
    GravarCampos(DM,Req);
    //sem data do proximo contato, usa a do PAR_TELEVENDAPROXCONTATO.
    if DM.TBTelevendasTEV_DATAPROX.IsNull then
    DM.TBTelevendasTEV_DATAPROX.Value     :=ProximoContato(DM);
    DM.TBTelevendasTEV_DTATUALIZACAO.Value:=Date;
    DM.TBTelevendasTEV_HRATUALIZACAO.Value:=Time;
    DM.TBTelevendasTEV_USUARIO.Value      :=Usuario.GetValue<String>('USU_APELIDO');
    CalcularTemperaturaData(DM);
    DM.TBTelevendas.Post;
    TEV_CODIGO:=DM.TBTelevendasTEV_CODIGO.Value;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  TEV_CODIGO: Integer;
begin
  try
    TEV_CODIGO:=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');

    FormMain.Logar(PrefixLog+'(excluir) '+TEV_CODIGO.ToString);

    AbrirAtendimento(DM,TEV_CODIGO);
    DM.TBTelevendas.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');
    Result:=Retorno;
  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function Baixar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  TEV_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    TEV_CODIGO:=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(baixar) '+TEV_CODIGO.ToString);

    AbrirAtendimento(DM,TEV_CODIGO);
    ConferirTelevenda(DM,Req);
    if DM.TBTelevendasTEV_STATUS.Value='B' then
    raise Exception.Create('Este atendimento já está baixado.');

    DM.AbrirEmpresaParametros;
    DM.TBTelevendas.Edit;
    DM.TBTelevendasTEV_STATUS.Value       :='B';
    DM.TBTelevendasTEV_BAIXADOPOR.Value   :=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBTelevendasTEV_DATABAIXA.Value    :=Date;
    DM.TBTelevendasTEV_REAGENDADO.Value   :='N';
    DM.TBTelevendasTEV_DTATUALIZACAO.Value:=Date;
    DM.TBTelevendasTEV_HRATUALIZACAO.Value:=Time;
    DM.TBTelevendasTEV_USUARIO.Value      :=Usuario.GetValue<String>('USU_APELIDO');
    CalcularTemperaturaData(DM);
    DM.TBTelevendas.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Reabrir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  TEV_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    TEV_CODIGO:=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(reabrir) '+TEV_CODIGO.ToString);

    AbrirAtendimento(DM,TEV_CODIGO);
    ConferirTelevenda(DM,Req);
    if DM.TBTelevendasTEV_STATUS.Value='A' then
    raise Exception.Create('Este atendimento já está aberto.');

    //o Firenet so troca o status (mantem quem baixou e a data da baixa).
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update TELEVENDAS set TEV_STATUS=''A'', TEV_USUARIO=:usuario, TEV_DTATUALIZACAO=:data, TEV_HRATUALIZACAO=:hora where TEV_CODIGO=:codigo');
    DM.Query1.ParamByName('usuario').AsString:=Usuario.GetValue<String>('USU_APELIDO');
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('codigo').AsInteger:=TEV_CODIGO;
    DM.Query1.ExecSQL;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Transferir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  TEV_CODIGO, TEV_VENDEDOR: Integer;
begin
  Usuario:=nil;
  try
    TEV_CODIGO  :=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    TEV_VENDEDOR:=SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');
    Obrigatorio(TEV_VENDEDOR.ToString,'Vendedor','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(transferir) '+TEV_CODIGO.ToString+' para o vendedor '+TEV_VENDEDOR.ToString);

    AbrirAtendimento(DM,TEV_CODIGO);
    ConferirTelevenda(DM,Req);
    if DM.TBTelevendasTEV_STATUS.Value='B' then
    raise Exception.Create('Não é possível alterar um atendimento baixado.');

    DM.AbrirEmpresaParametros;
    DM.TBTelevendas.Edit;
    DM.TBTelevendasTEV_VENDEDOR.Value     :=TEV_VENDEDOR;
    DM.TBTelevendasTEV_DTATUALIZACAO.Value:=Date;
    DM.TBTelevendasTEV_HRATUALIZACAO.Value:=Time;
    DM.TBTelevendasTEV_USUARIO.Value      :=Usuario.GetValue<String>('USU_APELIDO');
    CalcularTemperaturaData(DM);
    DM.TBTelevendas.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Fixar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FIXA=S: o atendimento passa a ser o fixo do cliente (desmarca os outros); FIXA=N: deixa de ser fixo.
var
  Retorno: TJSONObject;
  TEV_CODIGO: Integer;
  Fixa: String;
begin
  try
    TEV_CODIGO:=SoNumeros(Req.ContentFields.Field('TEV_CODIGO').AsString);
    Fixa      :=San(Req.ContentFields.Field('FIXA').AsString);
    Obrigatorio(TEV_CODIGO.ToString,'Código','0');
    if (Fixa<>'S') and (Fixa<>'N') then
    raise Exception.Create('Informe S ou N para fixar o atendimento.');

    FormMain.Logar(PrefixLog+'(fixar) '+TEV_CODIGO.ToString+': '+Fixa);

    AbrirAtendimento(DM,TEV_CODIGO);
    ConferirTelevenda(DM,Req);

    if Fixa='S' then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('update TELEVENDAS set TEV_FIXA=''N'' where TEV_FIXA=''S'' and TEV_CLIENTE=:cliente');
      DM.Query1.ParamByName('cliente').AsInteger:=DM.TBTelevendasTEV_CLIENTE.Value;
      DM.Query1.ExecSQL;
    end;

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update TELEVENDAS set TEV_FIXA=:fixa where TEV_CODIGO=:codigo');
    DM.Query1.ParamByName('fixa').AsString:=Fixa;
    DM.Query1.ParamByName('codigo').AsInteger:=TEV_CODIGO;
    DM.Query1.ExecSQL;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',AtendimentoJSON(DM,TEV_CODIGO));
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Reagendar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao FormCreate do Firenet: os contatos abertos e atrasados do vendedor passam para hoje (TEV_REAGENDADO=S).
//Vendedor: o do filtro da tela ou, sem ele, o do usuario logado (no Firenet era sempre o do usuario).
var
  Retorno: TJSONObject;
  TEV_VENDEDOR, Qtde: Integer;
begin
  try
    TEV_VENDEDOR:=SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString);
    if TEV_VENDEDOR=0 then TEV_VENDEDOR:=VendedorUsuario(DM,Req);
    Obrigatorio(TEV_VENDEDOR.ToString,'Vendedor','0');

    FormMain.Logar(PrefixLog+'(reagendar) vendedor '+TEV_VENDEDOR.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update TELEVENDAS set TEV_DATAPROX=:data, TEV_REAGENDADO=''S'' where TEV_DATAPROX<:data and TEV_STATUS=''A'' and TEV_VENDEDOR=:vendedor');
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('vendedor').AsInteger:=TEV_VENDEDOR;
    DM.Query1.ExecSQL;
    Qtde:=DM.Query1.RowsAffected;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Qtde.ToString+' contato(s) reagendado(s) para hoje.');
    Retorno.AddPair('contador',Qtde);
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function DadosCliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//o quadro "Cliente" do FormTeleVendas: dados de contato, saldo devedor (QYReceber), atendimento fixo (QYFixa) e historico dos atendimentos.
var
  Retorno, Dados: TJSONObject;
  CLI_CODIGO: Integer;
begin
  try
    CLI_CODIGO:=SoNumeros(Req.ContentFields.Field('CLI_CODIGO').AsString);
    Obrigatorio(CLI_CODIGO.ToString,'Cliente','0');

    FormMain.Logar(PrefixLog+'(cliente) '+CLI_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select CLI_CODIGO, CLI_NOME, CLI_CONTATO, CLI_DTNASC, CLI_FONE1, CLI_FONE2, CLI_FONE3, CLI_EMAIL, CLI_CIDADE, CLI_ESTADO, '+
      '(select coalesce(sum(REE_VALOR),0) from RECEBER where REE_CLIENTE=CLI_CODIGO and REE_STATUS=''A'') as SALDO '+
      'from CLIENTES where CLI_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');
    Dados:=DM.Query1.ToJSONObject;

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first(1) TEV_CODIGO, TEV_CLIENTE, TEV_DATA, TEV_DATAPROX, TEV_DESCRICAO, TEV_STATUS, MOT_DESCRICAO, VEN_NOME from TELEVENDAS '+
      'left join VENDEDORES on TEV_VENDEDOR=VEN_CODIGO '+
      'left join MOTIVOS on TEV_MOTIVO=MOT_CODIGO '+
      'where TEV_CLIENTE=:cliente and TEV_FIXA=''S'' order by TEV_CODIGO desc');
    DM.Query1.ParamByName('cliente').AsInteger:=CLI_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    Dados.AddPair('FIXA',TJSONNull.Create) else
    Dados.AddPair('FIXA',DM.Query1.ToJSONObject);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first(200) TEV_CODIGO, TEV_DATA, TEV_DATAPROX, TEV_HORAPROX, TEV_DESCRICAO, TEV_FIXA, TEV_REAGENDADO, TEV_STATUS, MOT_DESCRICAO, VEN_NOME from TELEVENDAS '+
      'left join VENDEDORES on TEV_VENDEDOR=VEN_CODIGO '+
      'left join MOTIVOS on TEV_MOTIVO=MOT_CODIGO '+
      'where TEV_CLIENTE=:cliente order by TEV_DATA desc, TEV_CODIGO desc');
    DM.Query1.ParamByName('cliente').AsInteger:=CLI_CODIGO;
    DM.Query1.Open;
    DM.Query1.FetchAll;
    Dados.AddPair('HISTORICO',DM.Query1.ToJSONArray);
    DM.Query1.Close;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Dados);
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Padroes(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//valores padrao de um atendimento novo (AfterInsert do Firenet). TEV_VENDEDOR/VEN_NOME: o vendedor do usuario (0 se ele nao for vendedor).
var
  Retorno, Dados: TJSONObject;
  Vendedor: Integer;
  Nome: String;
begin
  try
    DM.AbrirEmpresaParametros;

    Dados:=TJSONObject.Create;
    Dados.AddPair('TEV_DATA',FormatDateTime('yyyy-mm-dd',Date));
    Dados.AddPair('TEV_DATAPROX',FormatDateTime('yyyy-mm-dd',ProximoContato(DM)));
    Vendedor:=VendedorUsuario(DM,Req,Nome);
    Dados.AddPair('TEV_VENDEDOR',TJSONNumber.Create(Vendedor));
    Dados.AddPair('VEN_NOME',Nome);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Dados);
    Result:=Retorno;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Ligacoes(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//barra de status do Firenet: quantidade de ligacoes do vendedor na data do proximo contato (QYLigacoesDia).
var
  Retorno: TJSONObject;
  TEV_VENDEDOR: Integer;
begin
  try
    TEV_VENDEDOR:=SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString);
    if TEV_VENDEDOR=0 then TEV_VENDEDOR:=VendedorUsuario(DM,Req); //sem filtro: o do usuario logado.

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(TEV_CODIGO) as TOTALLIGACOES from TELEVENDAS where TEV_DATAPROX=:data and TEV_VENDEDOR=:vendedor');
    if Req.ContentFields.Field('TEV_DATAPROX').AsString='' then
    DM.Query1.ParamByName('data').AsDate:=Date else
    DM.Query1.ParamByName('data').AsDate:=Req.ContentFields.Field('TEV_DATAPROX').AsDate;
    DM.Query1.ParamByName('vendedor').AsInteger:=TEV_VENDEDOR;
    DM.Query1.Open;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',TJSONNumber.Create(DM.Query1.FieldByName('TOTALLIGACOES').AsInteger));
    Result:=Retorno;

    DM.Query1.Close;
  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

//###### RELATORIOS #######
//rel01..rel06: os relatorios do TeleVendasRel do Firenet, na mesma ordem e com o mesmo SQL (BitBtn1Click).
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
var Retorno, Usuario: TJSONObject;
  FormTeleVendasFast: TFormTeleVendasFast;
  QY: TFDQuery;
  Rel: TfrxReport;
  DataInicial, DataFinal: TDate;
  DATA, STATUS, TEMPERATURA, VEN_NOME, VIA_DESCRICAO, Where, Titulo: String;
  VEN_CODIGO, VIA_CODIGO, i: Integer;

  procedure V(const Nome, Valor: String);
  begin
    Rel.Variables[Nome]:=QuotedStr(Valor);
  end;

  function Cod(Valor: Integer): String;
  begin
    Result:=IfThen(Valor<>0,Valor.ToString,'');
  end;

  //filtros dos atendimentos (rel03..rel05): periodo pela data escolhida, status, vendedor e via.
  function WhereAtendimentos: String;
  begin
    if DATA='BAIXA'           then Result:='where (TEV_DATABAIXA between :datainicial and :datafinal)' else
    if DATA='CADASTRO'        then Result:='where (TEV_DTCADASTRO between :datainicial and :datafinal)' else
    if DATA='DEMONSTRACAO'    then Result:='where (TEV_DEMODATA between :datainicial and :datafinal)' else
    if DATA='PROXIMO CONTATO' then Result:='where (TEV_DATAPROX between :datainicial and :datafinal)' else
    Result:='where (TEV_DATA between :datainicial and :datafinal)'; //ATENDIMENTO.
    if STATUS='ABERTOS'  then Result:=Result+' and TEV_STATUS=''A''' else
    if STATUS='BAIXADOS' then Result:=Result+' and TEV_STATUS=''B''';
    if VEN_CODIGO<>0 then Result:=Result+' and TEV_VENDEDOR='+VEN_CODIGO.ToString;
    if VIA_CODIGO<>0 then Result:=Result+' and TEV_VIA='+VIA_CODIGO.ToString;
  end;

begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormTeleVendasFast:=nil;
  try
    {$REGION 'Variaveis'}
    DataInicial:=0;
    DataFinal:=0;
    if Numero<>2 then //"clientes nunca agendados" nao tem periodo.
    begin
      DataInicial:=Req.ContentFields.Field('datainicial').AsDate;
      DataFinal  :=Req.ContentFields.Field('datafinal').AsDate;
    end;
    DATA         :=UpperCase(San(Req.ContentFields.Field('DATA').AsString));
    STATUS       :=UpperCase(San(Req.ContentFields.Field('STATUS').AsString));
    TEMPERATURA  :=San(Req.ContentFields.Field('TEMPERATURA').AsString);
    VEN_CODIGO   :=SoNumeros(Req.ContentFields.Field('VEN_CODIGO').AsString);
    VEN_NOME     :=San(Req.ContentFields.Field('VEN_NOME').AsString);
    VIA_CODIGO   :=SoNumeros(Req.ContentFields.Field('VIA_CODIGO').AsString);
    VIA_DESCRICAO:=San(Req.ContentFields.Field('VIA_DESCRICAO').AsString);

    if Numero=1 then DATA:='PROXIMO CONTATO'; //no Firenet, o rel01 fixa a data no proximo contato.
    if (DATA<>'BAIXA') and (DATA<>'CADASTRO') and (DATA<>'DEMONSTRACAO') and (DATA<>'PROXIMO CONTATO') then DATA:='ATENDIMENTO';
    if (STATUS<>'ABERTOS') and (STATUS<>'BAIXADOS') then STATUS:='TODOS';
    if TEMPERATURA='' then TEMPERATURA:='TODAS';
    {$ENDREGION}

    FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+')');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormTeleVendasFast:=TFormTeleVendasFast.Create(nil);
    try
      //conexao da requisicao em todas as queries e transacoes do form (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      for i:=0 to FormTeleVendasFast.ComponentCount-1 do
        if FormTeleVendasFast.Components[i] is TFDQuery then TFDQuery(FormTeleVendasFast.Components[i]).Connection:=DM.FDConnection1 else
        if FormTeleVendasFast.Components[i] is TFDTransaction then TFDTransaction(FormTeleVendasFast.Components[i]).Connection:=DM.FDConnection1;

      QY :=FormTeleVendasFast.FindComponent('QY'+Format('%.2d',[Numero])) as TFDQuery;
      Rel:=FormTeleVendasFast.FindComponent('frxReport'+Numero.ToString) as TfrxReport;
      QY.Close;

      Where:='';
      case Numero of
        01: begin
              {$REGION 'Clientes sem agendamento no periodo'}
              Titulo:='Clientes sem agendamento';
              if VEN_CODIGO<>0 then Where:=' and CLI_TELEVENDA='+VEN_CODIGO.ToString;
              QY.SQL.Clear;
              QY.SQL.Add(
                'select CLI_NOME, CLI_CODIGO, CLI_FONE1, CLI_FONE2, CLI_FONE3, CLI_TELEVENDA, VEN_NOME from CLIENTES '+
                'left join VENDEDORES on CLI_TELEVENDA=VEN_CODIGO '+
                'where CLI_CODIGO not in '+
                '(select distinct(TEV_CLIENTE) from TELEVENDAS where '+
                'TEV_DATAPROX between :datainicial and :datafinal and TEV_STATUS=''A'') '+Where+' '+
                'order by VEN_NOME, CLI_NOME');
              {$ENDREGION}
            end;
        02: begin
              {$REGION 'Clientes nunca agendados'}
              Titulo:='Clientes nunca Agendados';
              if VEN_CODIGO<>0 then Where:=' and CLI_TELEVENDA='+VEN_CODIGO.ToString;
              QY.SQL.Clear;
              QY.SQL.Add(
                'select CLI_NOME, CLI_CODIGO, CLI_FONE1, CLI_FONE2, CLI_FONE3, CLI_TELEVENDA, VEN_NOME from CLIENTES '+
                'left join VENDEDORES on CLI_TELEVENDA=VEN_CODIGO '+
                'where not exists '+
                '(select TEV_CLIENTE from TELEVENDAS where TEV_CLIENTE=CLI_CODIGO) '+Where+' '+
                'order by VEN_NOME, CLI_NOME');
              {$ENDREGION}
            end;
        03: begin
              {$REGION 'Atendimentos por vendedor'}
              Titulo:='Atendimentos por vendedor.';
              QY.SQL.Clear;
              QY.SQL.Add(
                'select TEV_CODIGO, TEV_CLIENTE, TEV_DATA, TEV_DATABAIXA, TEV_DATAPROX, TEV_DESCRICAO, '+
                'TEV_STATUS, TEV_VENDEDOR, TEV_VIA, CLI_FONE1, CLI_NOME, VEN_NOME from TELEVENDAS '+
                'left join CLIENTES on TEV_CLIENTE=CLI_CODIGO '+
                'left join VENDEDORES on TEV_VENDEDOR=VEN_CODIGO '+WhereAtendimentos+' '+
                'order by VEN_NOME, CLI_NOME');
              {$ENDREGION}
            end;
        04: begin
              {$REGION 'Atendimentos por temperatura'}
              Titulo:='Atendimentos por temperatura.';
              Where:=WhereAtendimentos;
              //o Firenet so mostra a temperatura no cabecalho; aqui ela tambem filtra.
              if TEMPERATURA<>'TODAS' then Where:=Where+' and TEV_TEMPERATURA='+QuotedStr(TEMPERATURA);
              QY.SQL.Clear;
              QY.SQL.Add(
                'select TEV_CODIGO, TEV_CLIENTE, TEV_DATA, TEV_DATAPROX, TEV_STATUS, TEV_TEMPERATURA, '+
                'TEV_TEMPERATURADATA, TEV_VENDA, TEV_VENDEDOR, CLI_NOME, VEN_NOME from TELEVENDAS '+
                'left join CLIENTES on TEV_CLIENTE=CLI_CODIGO '+
                'left join VENDEDORES on TEV_VENDEDOR=VEN_CODIGO '+Where+' '+
                'order by VEN_NOME, TEV_TEMPERATURA, TEV_CLIENTE');
              {$ENDREGION}
            end;
        05: begin
              {$REGION 'Atendimentos por via de contato'}
              Titulo:='Atendimentos por via de contato.';
              QY.SQL.Clear;
              QY.SQL.Add(
                'select TEV_CODIGO, TEV_CLIENTE, TEV_DATA, TEV_DATABAIXA, TEV_DATAPROX, TEV_DESCRICAO, '+
                'TEV_STATUS, TEV_VENDEDOR, TEV_VIA, CLI_FONE1, CLI_NOME, VEN_NOME, VIA_DESCRICAO from TELEVENDAS '+
                'left join CLIENTES on TEV_CLIENTE=CLI_CODIGO '+
                'left join VENDEDORES on TEV_VENDEDOR=VEN_CODIGO '+
                'left join VIAS on TEV_VIA=VIA_CODIGO '+WhereAtendimentos+' '+
                'order by VIA_DESCRICAO, CLI_NOME');
              {$ENDREGION}
            end;
        06: begin
              {$REGION 'Estatisticas'}
              Titulo:='Estatísticas.';
              //o SQL do QY06 fica no .dfm, como no Firenet.
              {$ENDREGION}
            end;
      end;
      if Numero<>2 then
      begin
        QY.ParamByName('datainicial').AsDate:=DataInicial;
        QY.ParamByName('datafinal').AsDate:=DataFinal;
      end;
      QY.Open;

      V('TITULO',Titulo);
      CarregarLogoSVGFast(DM,Rel);
      V('USUARIO',Usuario.GetValue<String>('USU_APELIDO'));
      V('HEADER1',DM.TBEmpresaEMP_NOME.Value);
      V('HEADER2',DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      V('HEADER3',DM.TBEmpresaEMP_CNPJ.Value);
      if Numero<>2 then
      begin
        V('DATAINICIAL',DateToStr(DataInicial));
        V('DATAFINAL',DateToStr(DataFinal));
        V('DATA',DATA);
      end;
      if Numero>=3 then V('STATUS',STATUS);
      if Numero=4  then V('TEMPERATURA',TEMPERATURA);
      V('VEN_CODIGO',Cod(VEN_CODIGO));
      V('VEN_NOME',VEN_NOME);
      if (Numero>=3) and (Numero<=5) then
      begin
        V('VIA_CODIGO',Cod(VIA_CODIGO));
        V('VIA_DESCRICAO',VIA_DESCRICAO);
      end;

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(Rel,FormTeleVendasFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormTeleVendasFast);
      if Assigned(Usuario) then FreeAndNil(Usuario);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

procedure AbrirAtendimento(DM: TDMFirenet; Codigo: Integer);
//abre a TBTelevendas no atendimento (0 = vazia, para inserir).
begin
  DM.TBTelevendas.Close;
  DM.TBTelevendas.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBTelevendas.Open;
  if (Codigo<>0) and DM.TBTelevendas.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

function AtendimentoJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
//reabre o atendimento para devolver tambem os campos dos joins (CLI_NOME, MOT_DESCRICAO, VEN_NOME, VIA_DESCRICAO).
begin
  AbrirAtendimento(DM,Codigo);
  Result:=DM.TBTelevendas.ToJSONObject;
  DM.TBTelevendas.Close;
end;

procedure SetDataReq(Req: THorseRequest; Field: TField; const Nome: String);
//data aaaa-mm-dd do PettFieldDate; vazia grava nulo.
begin
  if Req.ContentFields.Field(Nome).AsString='' then
  Field.Clear else
  Field.AsDateTime:=Req.ContentFields.Field(Nome).AsDate;
end;

procedure SetHoraReq(Req: THorseRequest; Field: TField; const Nome: String);
//hora hh:nn:ss do PettFieldMask; vazia ou incompleta grava nulo.
var
  Valor: String;
begin
  Valor:=Req.ContentFields.Field(Nome).AsString;
  if (Valor='') or (Pos('_',Valor)>0) then
  Field.Clear else
  Field.AsDateTime:=Req.ContentFields.Field(Nome).AsTime;
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest);
//campos editaveis do atendimento (os mesmos do FormTeleVendas).
begin
  DM.TBTelevendasTEV_VENDEDOR.Value   :=SoNumeros(Req.ContentFields.Field('TEV_VENDEDOR').AsString);
  DM.TBTelevendasTEV_MOTIVO.Value     :=SoNumeros(Req.ContentFields.Field('TEV_MOTIVO').AsString);
  DM.TBTelevendasTEV_VIA.Value        :=SoNumeros(Req.ContentFields.Field('TEV_VIA').AsString);
  DM.TBTelevendasTEV_DESCRICAO.Value  :=Copy(San(Req.ContentFields.Field('TEV_DESCRICAO').AsString),1,50);
  DM.TBTelevendasTEV_TEMPERATURA.Value:=San(Req.ContentFields.Field('TEV_TEMPERATURA').AsString);
  DM.TBTelevendasTEV_OBSERVACOES.Value:=San(Req.ContentFields.Field('TEV_OBSERVACOES').AsString,0);
  if SoNumeros(Req.ContentFields.Field('TEV_VENDA').AsString)=0 then
  DM.TBTelevendasTEV_VENDA.Clear else
  DM.TBTelevendasTEV_VENDA.Value:=SoNumeros(Req.ContentFields.Field('TEV_VENDA').AsString);
  SetDataReq(Req,DM.TBTelevendasTEV_DATAPROX,'TEV_DATAPROX');
  SetHoraReq(Req,DM.TBTelevendasTEV_HORAPROX,'TEV_HORAPROX');
  SetDataReq(Req,DM.TBTelevendasTEV_DEMODATA,'TEV_DEMODATA');
  SetHoraReq(Req,DM.TBTelevendasTEV_DEMOHORA,'TEV_DEMOHORA');
end;

procedure CalcularTemperaturaData(DM: TDMFirenet);
//igual ao BeforePost da TBTelevendas do Firenet (DataMod2): data da temperatura = cadastro + dias do PAR_TEMPERATURAn.
//Precisa do DM.AbrirEmpresaParametros antes.
var
  Temperatura: String;
begin
  Temperatura:=DM.TBTelevendasTEV_TEMPERATURA.Value;
  if Temperatura='01 - SUPER QUENTE' then DM.TBTelevendasTEV_TEMPERATURADATA.Value:=DM.TBTelevendasTEV_DTCADASTRO.Value+DM.TBParametrosPAR_TEMPERATURA1.Value;
  if Temperatura='02 - QUENTE'       then DM.TBTelevendasTEV_TEMPERATURADATA.Value:=DM.TBTelevendasTEV_DTCADASTRO.Value+DM.TBParametrosPAR_TEMPERATURA2.Value;
  if Temperatura='03 - MORNO'        then DM.TBTelevendasTEV_TEMPERATURADATA.Value:=DM.TBTelevendasTEV_DTCADASTRO.Value+DM.TBParametrosPAR_TEMPERATURA3.Value;
  if Temperatura='04 - FRIO'         then DM.TBTelevendasTEV_TEMPERATURADATA.Value:=DM.TBTelevendasTEV_DTCADASTRO.Value+DM.TBParametrosPAR_TEMPERATURA4.Value;
  if Temperatura='05 - SUPER FRIO'   then DM.TBTelevendasTEV_TEMPERATURADATA.Value:=DM.TBTelevendasTEV_DTCADASTRO.Value+DM.TBParametrosPAR_TEMPERATURA5.Value;
end;

function ProximoContato(DM: TDMFirenet): TDate;
//igual ao AfterInsert do Firenet: hoje + PAR_TELEVENDAPROXCONTATO; caindo no sabado ou no domingo, passa para segunda.
//Precisa do DM.AbrirEmpresaParametros antes.
begin
  Result:=Date+DM.TBParametrosPAR_TELEVENDAPROXCONTATO.Value;
  if DayOfWeek(Result)=1 then Result:=Result+1 else //domingo.
  if DayOfWeek(Result)=7 then Result:=Result+2;     //sabado.
end;

procedure ConferirTelevenda(DM: TDMFirenet; Req: THorseRequest);
//AfterEdit da TBTelevendas do Firenet: o usuario ligado a um vendedor so altera os atendimentos dele;
//quem nao e vendedor (supervisor) altera todos. Precisa do atendimento aberto (AbrirAtendimento).
var Vendedor: Integer;
begin
  Vendedor:=VendedorUsuario(DM,Req);
  if (Vendedor<>0) and (DM.TBTelevendasTEV_VENDEDOR.Value<>Vendedor) then
  raise Exception.Create('Impossível alterar o atendimento de outro televenda.');
end;

function Erro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
