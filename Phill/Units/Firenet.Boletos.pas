//Atualizacoes:
//2026.12.01 - Criada a partir do FormBoletos do Firenet: cadastro, itens (contas a receber), baixar, estornar, cancelar, calcular multa e juros,
//             imprimir o boleto (BoletosFast, frxReport10) e os 4 relatorios do BoletosRel (rel01..rel04). Remessa, retorno, API, e-mail,
//             WhatsApp, EDI e Selecionar ficam para depois.
//2026.12.01 - Baixar: a baixa (boleto, contas a receber e fluxo de caixa) foi para o BaixarBoleto do BoletosComum, usado tambem pela API do banco.
//2026.12.01 - PDFBoleto: o PDF do boleto saiu do Imprimir para ser usado tambem pelo envio por WhatsApp (Firenet.WhatsApp).
//2026.12.02 - Vendedor do fluxo de caixa na baixa: o da tela, o do usuario logado (USE_VENDEDOR) ou o da primeira conta a receber.
//2026.12.07 - PDFBoletos: varios boletos num PDF so (GerarBoletosFast do Firenet), usado pelo envio da NF-e; o PDFBoleto chama ele.
//2026.12.08 - Ops email e whatsapp (unit BoletosEnvio): envio do boleto por e-mail e por WhatsApp como no FormBoletos do Firenet.
//2026.12.08 - Selecao de boletos (FormBoletosSelecionar): ops selecao e gruposselecao (livres), imprimirselecao e emailselecao (registradas).
unit Firenet.Boletos;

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
function Conta(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Receber(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function IncluirItens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ExcluirItens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Baixar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Estornar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Cancelar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function CalcularJuros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Imprimir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function PDFBoleto(DM: TDMFirenet; Codigo: Integer; const OpRecibo: String): String;
function PDFBoletos(DM: TDMFirenet; const Codigos: TArray<Integer>; const OpRecibo: String): String;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;

const
  PrefixLog='FIRENET.BOLETOS: ';
  Campos='BOL_CODIGO, BOL_NOSSONUMERO, BOL_CLIENTE, BOL_NOME, BOL_DTCADASTRO, BOL_DTVENCIMENTO, BOL_DTPAGAMENTO, BOL_VALORTOTAL, '+
         'BOL_VALORPAGO, BOL_STATUS, BOL_CONTA, CON_NOME, BOL_DTATUALIZACAO, BOL_USUARIO';

implementation
uses Data.DB, System.DateUtils, System.StrUtils, Acessos, Funcoes, FuncoesFirenet, BoletosCalculos, BoletosComum, BoletosFast,
  FireDAC.Comp.Client, frxClass, BoletosEnvio;

procedure AbrirBoleto(DM: TDMFirenet; Codigo: Integer); forward;
procedure AbrirItens(DM: TDMFirenet; Codigo: Integer); forward;
procedure ExigirAberto(DM: TDMFirenet); forward;
procedure SetarCliente(DM: TDMFirenet; Cliente: Integer); forward;
procedure SetarConta(DM: TDMFirenet; Conta: Integer); forward;
procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest); forward;
procedure Recalcular(DM: TDMFirenet; Codigo: Integer; const Apelido: String); forward;
function VendedorBaixa(DM: TDMFirenet; Req: THorseRequest): Integer; forward;
function VendedorTela(DM: TDMFirenet; Req: THorseRequest): Integer; forward;
function BoletoJSON(DM: TDMFirenet): TJSONObject; forward;
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/boletos', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar, conta (padroes da conta) e receber (contas para incluir).
  RegistrarFuncao('firenet/boletos','visualizar',   'Boletos','Visualizar');
  RegistrarFuncao('firenet/boletos','atualizar',    'Boletos','Editar');
  RegistrarFuncao('firenet/boletos','inserir',      'Boletos','Incluir');
  RegistrarFuncao('firenet/boletos','excluir',      'Boletos','Excluir');
  RegistrarFuncao('firenet/boletos','incluiritens', 'Boletos','Incluir itens');
  RegistrarFuncao('firenet/boletos','excluiritens', 'Boletos','Excluir itens');
  RegistrarFuncao('firenet/boletos','baixar',       'Boletos','Baixar boleto');
  RegistrarFuncao('firenet/boletos','estornar',     'Boletos','Estornar baixa');
  RegistrarFuncao('firenet/boletos','cancelar',     'Boletos','Cancelar boleto');
  RegistrarFuncao('firenet/boletos','calcularjuros','Boletos','Calcular multa e juros');
  RegistrarFuncao('firenet/boletos','imprimir',     'Boletos','Imprimir boleto');
  RegistrarFuncao('firenet/boletos','email',        'Boletos','Enviar por e-mail');
  RegistrarFuncao('firenet/boletos','whatsapp',     'Boletos','Enviar por WhatsApp');
  RegistrarFuncao('firenet/boletos','imprimirselecao','Boletos','Selecionar: imprimir os selecionados');
  RegistrarFuncao('firenet/boletos','emailselecao', 'Boletos','Selecionar: enviar os selecionados por e-mail');
  RegistrarFuncao('firenet/boletos','rel01',        'Boletos','Relatório de boletos por cliente');
  RegistrarFuncao('firenet/boletos','rel02',        'Boletos','Relatório de boletos por cliente com itens');
  RegistrarFuncao('firenet/boletos','rel03',        'Boletos','Relatório de boletos por conta');
  RegistrarFuncao('firenet/boletos','rel04',        'Boletos','Relatório de boletos por conta com itens');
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

      //relatorios: so rel01..rel04 exatos (cada um e uma funcao no controle de acessos).
      NumRel:=StrToIntDef(Copy(Operacao,4,2),0);
      if (NumRel<1) or (NumRel>4) or (Operacao<>Format('rel%.2d',[NumRel])) then NumRel:=0;

      if Operacao='listar'        then Res.Send( Listar(DM,Req)        ).Status(200) else
      if Operacao='visualizar'    then Res.Send( Visualizar(DM,Req)    ).Status(200) else
      if Operacao='atualizar'     then Res.Send( Atualizar(DM,Req)     ).Status(200) else
      if Operacao='inserir'       then Res.Send( Inserir(DM,Req)       ).Status(200) else
      if Operacao='excluir'       then Res.Send( Excluir(DM,Req)       ).Status(200) else
      if Operacao='localizar'     then Res.Send( Localizar(DM,Req)     ).Status(200) else
      if Operacao='conta'         then Res.Send( Conta(DM,Req)         ).Status(200) else
      if Operacao='receber'       then Res.Send( Receber(DM,Req)       ).Status(200) else
      if Operacao='incluiritens'  then Res.Send( IncluirItens(DM,Req)  ).Status(200) else
      if Operacao='excluiritens'  then Res.Send( ExcluirItens(DM,Req)  ).Status(200) else
      if Operacao='baixar'        then Res.Send( Baixar(DM,Req)        ).Status(200) else
      if Operacao='estornar'      then Res.Send( Estornar(DM,Req)      ).Status(200) else
      if Operacao='cancelar'      then Res.Send( Cancelar(DM,Req)      ).Status(200) else
      if Operacao='calcularjuros' then Res.Send( CalcularJuros(DM,Req) ).Status(200) else
      if Operacao='imprimir'      then Res.Send( Imprimir(DM,Req)      ).Status(200) else
      if Operacao='email'         then Res.Send( BoletosEnvio.Email(DM,Req) ).Status(200) else
      if Operacao='whatsapp'      then Res.Send( BoletosEnvio.MensagemWhatsApp(DM,Req) ).Status(200) else
      if Operacao='selecao'         then Res.Send( BoletosEnvio.Selecao(DM,Req)         ).Status(200) else
      if Operacao='imprimirselecao' then Res.Send( BoletosEnvio.ImprimirSelecao(DM,Req) ).Status(200) else
      if Operacao='gruposselecao'   then Res.Send( BoletosEnvio.GruposSelecao(DM,Req)   ).Status(200) else
      if Operacao='emailselecao'    then Res.Send( BoletosEnvio.EmailSelecao(DM,Req)    ).Status(200) else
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
//filtros do BoletosLoc do Firenet.
var
  Pagina, Registros, Skip, BOL_CODIGO, BOL_CLIENTE: Integer;
  Where, BOL_NOSSONUMERO, BOL_NOME, BOL_STATUS, TIPODATA: String;
  Ret: TJSONObject;
  ComDatas: Boolean;
begin
  try
    Pagina         :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    BOL_CODIGO     :=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    BOL_CLIENTE    :=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    BOL_NOSSONUMERO:=San(Req.ContentFields.Field('BOL_NOSSONUMERO').AsString);
    BOL_NOME       :=San(Req.ContentFields.Field('BOL_NOME').AsString);
    BOL_STATUS     :=San(Req.ContentFields.Field('BOL_STATUS').AsString,3);
    TIPODATA       :=San(Req.ContentFields.Field('TIPODATA').AsString);
    ComDatas:=(Req.ContentFields.Field('datainicial').AsString<>'') and (Req.ContentFields.Field('datafinal').AsString<>'');

    Where:='';
    if BOL_CODIGO<>0       then Where:=Where+' and BOL_CODIGO='+BOL_CODIGO.ToString;
    if BOL_CLIENTE<>0      then Where:=Where+' and BOL_CLIENTE='+BOL_CLIENTE.ToString;
    if BOL_NOSSONUMERO<>'' then Where:=Where+' and BOL_NOSSONUMERO like '+QuotedStr(BOL_NOSSONUMERO+'%');
    if BOL_NOME<>''        then Where:=Where+' and BOL_NOME like '+QuotedStr(BOL_NOME+'%');
    if BOL_STATUS<>''      then Where:=Where+' and BOL_STATUS='+QuotedStr(Copy(BOL_STATUS,1,1));
    if ComDatas then
    begin
      if TIPODATA='CADASTRO' then
      Where:=Where+' and BOL_DTCADASTRO between :datainicial and :datafinal' else
      Where:=Where+' and BOL_DTVENCIMENTO between :datainicial and :datafinal';
    end;

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+BOL_CODIGO.ToString+', CLIENTE: '+BOL_CLIENTE.ToString+
      ', NOME: '+BOL_NOME+', STATUS: '+BOL_STATUS);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from BOLETOS '+
      'left join CONTAS on BOL_CONTA=CON_CODIGO where 1=1 '+Where+' order by BOL_CODIGO desc');
    if ComDatas then
    begin
      DM.Query1.ParamByName('datainicial').AsDate:=Req.ContentFields.Field('datainicial').AsDate;
      DM.Query1.ParamByName('datafinal').AsDate:=Req.ContentFields.Field('datafinal').AsDate;
    end;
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
var BOL_CODIGO: Integer;
begin
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+BOL_CODIGO.ToString);

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  BOL_CODIGO, BOL_CLIENTE, BOL_CONTA: Integer;
begin
  Usuario:=nil;
  try
    BOL_CODIGO :=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    BOL_CLIENTE:=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    BOL_CONTA  :=SoNumeros(Req.ContentFields.Field('BOL_CONTA').AsString);
    Obrigatorio(BOL_CLIENTE.ToString,'Cliente','0');
    Obrigatorio(BOL_CONTA.ToString,'Conta','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+BOL_CODIGO.ToString);

    AbrirBoleto(DM,BOL_CODIGO);
    ExigirAberto(DM); //AfterEdit da TBBoletos do Firenet.
    DM.TBBoletos.Edit;
    //como no Firenet (saida dos campos cliente e conta), so troca os dados quando o codigo muda.
    if BOL_CLIENTE<>DM.TBBoletosBOL_CLIENTE.Value then SetarCliente(DM,BOL_CLIENTE);
    if BOL_CONTA<>DM.TBBoletosBOL_CONTA.Value then SetarConta(DM,BOL_CONTA);
    GravarCampos(DM,Req);
    PrepararBoleto(DM,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBBoletos.Post;

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:Exception do
    begin
      if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  BOL_CODIGO, BOL_CLIENTE, BOL_CONTA: Integer;
  Apelido: String;
begin
  Usuario:=nil;
  try
    BOL_CLIENTE:=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    BOL_CONTA  :=SoNumeros(Req.ContentFields.Field('BOL_CONTA').AsString);
    Obrigatorio(BOL_CLIENTE.ToString,'Cliente','0');
    Obrigatorio(BOL_CONTA.ToString,'Conta','0');

    Usuario:=GetUserFromToken(Req);
    Apelido:=Usuario.GetValue<String>('USU_APELIDO');

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBBoletos.Close;
    DM.TBBoletos.ParamByName('codigo').AsInteger:=-1;
    DM.TBBoletos.Open;
    DM.TBBoletos.Insert;
    //padroes do AfterInsert da TBBoletos do Firenet (DataMod2).
    DM.TBBoletosBOL_ACEITE.Value:='N';
    DM.TBBoletosBOL_DESCPORC.AsExtended:=0;
    DM.TBBoletosBOL_DESCTIPO.Value:='0 - SEM DESCONTO';
    DM.TBBoletosBOL_DESCVALOR.AsExtended:=0;
    DM.TBBoletosBOL_DIASBAIXA.Value:=0;
    DM.TBBoletosBOL_DIASPROTESTO.Value:=0;
    DM.TBBoletosBOL_DTCADASTRO.Value:=Date;
    DM.TBBoletosBOL_HRCADASTRO.Value:=Time;
    DM.TBBoletosBOL_DTVENCIMENTO.Value:=Date;
    DM.TBBoletosBOL_GEROUREMESSA.Value:='N';
    DM.TBBoletosBOL_MORAJUROS.AsExtended:=0;
    DM.TBBoletosBOL_MULTA.AsExtended:=0;
    DM.TBBoletosBOL_STATUS.Value:='A';
    DM.TBBoletosBOL_VALORBOLETO.AsExtended:=0;
    DM.TBBoletosBOL_VALORITENS.AsExtended:=0;
    DM.TBBoletosBOL_VALORJUROS.AsExtended:=0;
    DM.TBBoletosBOL_VALORMULTA.AsExtended:=0;
    DM.TBBoletosBOL_VALORPAGO.AsExtended:=0;
    DM.TBBoletosBOL_VALORTOTAL.AsExtended:=0;
    SetarCliente(DM,BOL_CLIENTE);
    SetarConta(DM,BOL_CONTA);
    GravarCampos(DM,Req);
    PrepararBoleto(DM,Apelido);
    DM.TBBoletos.Post; //o codigo vem do GEN_BOLETOS (InsertSQL do UPBoletos, com RETURNING).
    BOL_CODIGO:=DM.TBBoletosBOL_CODIGO.Value;

    //grava de novo para o nosso numero, o codigo de barras e a linha digitavel sairem com o codigo do boleto.
    Recalcular(DM,BOL_CODIGO,Apelido);

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:exception do
    begin
      if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var BOL_CODIGO: Integer;
begin
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    if BOL_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+BOL_CODIGO.ToString);

    AbrirBoleto(DM,BOL_CODIGO);

    //os itens sao FK do boleto: no Firenet, a exclusao com itens para no erro do banco.
    AbrirItens(DM,BOL_CODIGO);
    if not DM.TBBoletosItens.IsEmpty then
    raise Exception.Create('O boleto tem itens. Elimine os itens antes de excluir o boleto.');
    DM.TBBoletosItens.Close;

    DM.TBBoletos.Delete;

    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var BOL_CODIGO: Integer;
begin
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    if BOL_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+BOL_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select BOL_CODIGO, BOL_NOSSONUMERO, BOL_CLIENTE, BOL_NOME, BOL_DTVENCIMENTO, BOL_VALORTOTAL, BOL_STATUS from BOLETOS where BOL_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=BOL_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Conta(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//padroes do boleto que vem da conta (DBEdit15Exit do FormBoletos): a tela aplica quando a conta muda e o usuario
//pode alterar depois. Os dados do banco/agencia/cedente vao so para mostrar; quem grava e o SetarConta.
var CON_CODIGO: Integer;
begin
  try
    CON_CODIGO:=SoNumeros(Req.ContentFields.Field('CON_CODIGO').AsString);
    if CON_CODIGO=0 then
    raise Exception.Create('Conta não informada.');

    FormMain.Logar(PrefixLog+'(conta) '+CON_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select CON_CODIGO as BOL_CONTA, CON_BAIXACODIGO as BOL_BAIXACODIGO, CON_CARTEIRA as BOL_CARTEIRA, CON_CARTEIRACOD as BOL_CARTEIRACOD, '+
      'CON_CONVENIO as BOL_CONVENIO, CON_DESCONTOTIPO as BOL_DESCONTOTIPO, CON_DIASBAIXA as BOL_DIASBAIXA, CON_DIASPROTESTO as BOL_DIASPROTESTO, '+
      'CON_ESPECIE as BOL_ESPECIE, CON_ESPECIEDOC as BOL_ESPECIEDOC, CON_INSTRUCAO1 as BOL_INSTRUCAO1, CON_INSTRUCAO2 as BOL_INSTRUCAO2, '+
      'CON_INSTRUCAO3 as BOL_INSTRUCAO3, CON_INSTRUCAO4 as BOL_INSTRUCAO4, CON_INSTRUCAO5 as BOL_INSTRUCAO5, CON_LOCALPAGTO as BOL_LOCALPAGTO, '+
      'CON_MODALIDADE as BOL_MODALIDADE, CON_MORACODIGO as BOL_MORACODIGO, CON_MORAJUROS as BOL_MORAJUROS, CON_MORATIPO as BOL_MORATIPO, '+
      'CON_MULTA as BOL_MULTA, CON_MULTATIPO as BOL_MULTATIPO, CON_PROTESTOCODIGO as BOL_PROTESTOCODIGO, CON_PROTESTOTIPO as BOL_PROTESTOTIPO, '+
      'CON_VALORBOLETO as BOL_VALORBOLETO, BAN_NOME, CON_AGENCIA, CON_AGENCIADIGITO, CON_BANCO, CON_CEDENTE, CON_CEDENTEDIGITO, CON_CONTA, '+
      'CON_CONTADIGITO, CON_NOME from CONTAS left join BANCOS on CON_BANCO=BAN_CODIGO where CON_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=CON_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Conta não encontrada.');

    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Receber(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//contas a receber em aberto do cliente do boleto, para incluir no boleto (FormBoletosItens do Firenet).
var
  Ret: TJSONObject;
  BOL_CLIENTE, REE_CODIGO: Integer;
  REE_NUMDOCTO, REE_VALOR, Where: String;
  ComDatas: Boolean;
begin
  try
    BOL_CLIENTE :=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    REE_CODIGO  :=SoNumeros(Req.ContentFields.Field('REE_CODIGO').AsString);
    REE_NUMDOCTO:=San(Req.ContentFields.Field('REE_NUMDOCTO').AsString);
    REE_VALOR   :=San(Req.ContentFields.Field('REE_VALOR').AsString,5);
    ComDatas:=(Req.ContentFields.Field('datainicial').AsString<>'') and (Req.ContentFields.Field('datafinal').AsString<>'');
    if BOL_CLIENTE=0 then
    raise Exception.Create('Cliente não informado.');

    Where:='';
    if REE_CODIGO<>0    then Where:=Where+' and REE_CODIGO='+REE_CODIGO.ToString;
    if REE_NUMDOCTO<>'' then Where:=Where+' and REE_NUMDOCTO like '+QuotedStr(REE_NUMDOCTO+'%');
    if REE_VALOR<>''    then Where:=Where+' and REE_VALOR like '+QuotedStr(REE_VALOR+'%');
    if ComDatas         then Where:=Where+' and REE_DTVENCIMENTO between :datainicial and :datafinal';

    FormMain.Logar(PrefixLog+'(receber) cliente '+BOL_CLIENTE.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select REE_CODIGO, REE_TIPODOCTO, REE_NUMDOCTO, REE_PARCELANUM, REE_PARCELAQTDE, REE_DTEMISSAO, REE_DTVENCIMENTO, '+
      'REE_VALOR, REE_VALORACESSORIAS, REE_BOLETO, REE_CONTA, CON_NOME, REE_VENDEDOR from RECEBER '+
      'left join CONTAS on REE_CONTA=CON_CODIGO '+
      'where REE_CLIENTE=:cliente and REE_STATUS=''A'' '+Where+' order by REE_DTVENCIMENTO, REE_CODIGO');
    DM.Query1.ParamByName('cliente').AsInteger:=BOL_CLIENTE;
    if ComDatas then
    begin
      DM.Query1.ParamByName('datainicial').AsDate:=Req.ContentFields.Field('datainicial').AsDate;
      DM.Query1.ParamByName('datafinal').AsDate:=Req.ContentFields.Field('datafinal').AsDate;
    end;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Ret:=TJSONObject.Create;
    Ret.AddPair('erro','N');
    Ret.AddPair('contador',DM.Query1.RecordCount);
    Ret.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Ret;
    DM.Query1.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function IncluirItens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BitBtn3Click do FormBoletosItens: inclui as contas a receber escolhidas (RECEBER = codigos separados por virgula),
//marca o REE_BOLETO e recalcula o boleto.
var
  Usuario: TJSONObject;
  BOL_CODIGO, Codigo, Qtde: Integer;
  Lista: TArray<String>;
  Item: String;
begin
  Usuario:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    Lista:=Req.ContentFields.Field('RECEBER').AsString.Split([',']);
    if Length(Lista)=0 then
    raise Exception.Create('Nenhuma conta selecionada.');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(incluiritens) '+BOL_CODIGO.ToString+': '+Req.ContentFields.Field('RECEBER').AsString);

    AbrirBoleto(DM,BOL_CODIGO);
    if DM.TBBoletosBOL_STATUS.Value='B' then
    raise Exception.Create('Este boleto já foi baixado. Não é possível incluir mais itens.');
    ExigirAberto(DM);

    AbrirItens(DM,BOL_CODIGO);
    Qtde:=0;
    for Item in Lista do
    begin
      Codigo:=StrToIntDef(Trim(Item),0);
      if Codigo=0 then Continue;

      //a conta precisa ser do cliente do boleto e estar em aberto (a lista do FormBoletosItens so mostra essas).
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('select count(*) as QTDE from RECEBER where REE_CODIGO=:codigo and REE_CLIENTE=:cliente and REE_STATUS=''A''');
      DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
      DM.Query1.ParamByName('cliente').AsInteger:=DM.TBBoletosBOL_CLIENTE.Value;
      DM.Query1.Open;
      if DM.Query1.FieldByName('QTDE').AsInteger=0 then
      raise Exception.Create('A conta a receber '+Codigo.ToString+' não está em aberto ou não é do cliente do boleto.');
      DM.Query1.Close;

      DM.TBBoletosItens.Insert;
      DM.TBBoletosItensBOI_BOLETO.Value:=BOL_CODIGO;
      DM.TBBoletosItensBOI_RECEBER.Value:=Codigo;
      DM.TBBoletosItens.Post;

      //atualiza a conta a receber com o número do boleto.
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('update RECEBER set REE_BOLETO=:boleto where REE_CODIGO=:codigo');
      DM.Query1.ParamByName('boleto').AsInteger:=BOL_CODIGO;
      DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
      DM.Query1.ExecSQL;
      Inc(Qtde);
    end;
    DM.TBBoletosItens.Close;

    //AfterPost da TBBoletosItens: CalcularTotaisBoleto(True).
    Recalcular(DM,BOL_CODIGO,Usuario.GetValue<String>('USU_APELIDO'));

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    Result.AddPair('aviso','Incluída(s) '+Qtde.ToString+' conta(s) a receber no boleto.');
    DM.TBBoletos.Close;

  except on ex:exception do
    begin
      if DM.TBBoletosItens.State in [dsInsert, dsEdit] then DM.TBBoletosItens.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function ExcluirItens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BitBtn2Click (BOI_CODIGO = um item) e BitBtn7Click (sem BOI_CODIGO = todos) do FormBoletos.
//Como no Firenet, o REE_BOLETO da conta a receber fica como esta.
var
  Usuario: TJSONObject;
  BOL_CODIGO, BOI_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    BOI_CODIGO:=SoNumeros(Req.ContentFields.Field('BOI_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(excluiritens) '+BOL_CODIGO.ToString+' item '+BOI_CODIGO.ToString);

    AbrirBoleto(DM,BOL_CODIGO);
    if DM.TBBoletosBOL_STATUS.Value='B' then
    raise Exception.Create('Boleto já baixado.');
    ExigirAberto(DM);

    AbrirItens(DM,BOL_CODIGO);
    if DM.TBBoletosItens.IsEmpty then
    raise Exception.Create('Não existe nenhum item para excluir.');

    if BOI_CODIGO<>0 then
    begin
      if not DM.TBBoletosItens.Locate('BOI_CODIGO',BOI_CODIGO,[]) then
      raise Exception.Create('Item não encontrado neste boleto.');
      DM.TBBoletosItens.Delete;
    end else
    begin
      DM.TBBoletosItens.First;
      while not DM.TBBoletosItens.Eof do
      DM.TBBoletosItens.Delete;
    end;
    DM.TBBoletosItens.Close;

    Recalcular(DM,BOL_CODIGO,Usuario.GetValue<String>('USU_APELIDO'));

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Baixar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BaixarBoleto1Click do FormBoletos + FormBoletosBaixar: baixa o boleto e as contas a receber dele (a primeira recebe a
//diferenca se o valor pago for maior) e lanca a entrada no fluxo de caixa. A baixa fica no BaixarBoleto (BoletosComum),
//que a consulta de pagamentos pela API do banco (Firenet.BoletosAPI) tambem usa.
var
  Usuario: TJSONObject;
  BOL_CODIGO: Integer;
  BOL_DTPAGAMENTO: TDate;
  BOL_VALORPAGO: Extended;
  Apelido: String;
begin
  Usuario:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    if Req.ContentFields.Field('BOL_DTPAGAMENTO').AsString='' then
    raise Exception.Create('Informe a data de pagamento.');
    BOL_DTPAGAMENTO:=Req.ContentFields.Field('BOL_DTPAGAMENTO').AsDate;
    BOL_VALORPAGO:=Req.ContentFields.Field('BOL_VALORPAGO').AsExtended;
    if BOL_VALORPAGO<=0 then
    raise Exception.Create('Informe o valor pago.');

    Usuario:=GetUserFromToken(Req);
    Apelido:=Usuario.GetValue<String>('USU_APELIDO');

    FormMain.Logar(PrefixLog+'(baixar) '+BOL_CODIGO.ToString);

    //vendedor do fluxo de caixa: o da tela, o do usuario ou (0) o da primeira conta a receber do boleto.
    BaixarBoleto(DM,BOL_CODIGO,BOL_DTPAGAMENTO,BOL_VALORPAGO,VendedorTela(DM,Req),Apelido);

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:exception do
    begin
      if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Estornar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//EstornarBaixa1Click do FormBoletos: reabre as contas a receber e o boleto e lanca a saida do valor pago no fluxo de caixa.
var
  Usuario: TJSONObject;
  BOL_CODIGO, Vendedor: Integer;
  Apelido: String;
begin
  Usuario:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);
    Apelido:=Usuario.GetValue<String>('USU_APELIDO');

    FormMain.Logar(PrefixLog+'(estornar) '+BOL_CODIGO.ToString);

    AbrirBoleto(DM,BOL_CODIGO);
    if DM.TBBoletosBOL_STATUS.Value<>'B' then
    raise Exception.Create('Este boleto não está baixado.');

    //verifica se tem alguma conta a receber já estornada.
    AbrirItens(DM,BOL_CODIGO);
    DM.TBBoletosItens.First;
    while not DM.TBBoletosItens.Eof do
    begin
      if DM.TBBoletosItensREE_STATUS.Value='A' then
      raise Exception.Create('Já existe uma ou mais contas a receber estornadas neste boleto. '+
                             'As contas a receber que compõem um boleto devem ser estornadas somente através do boleto.');
      DM.TBBoletosItens.Next;
    end;

    Vendedor:=VendedorBaixa(DM,Req);

    DM.TBBoletosItens.First;
    while not DM.TBBoletosItens.Eof do
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('update RECEBER set REE_STATUS=''A'', REE_VALORPAGO=0, REE_DTPAGAMENTO=null, REE_TIPOBAIXA=null, REE_NOVOCODIGO=null where REE_CODIGO=:codigo');
      DM.Query1.ParamByName('codigo').AsInteger:=DM.TBBoletosItensBOI_RECEBER.Value;
      DM.Query1.ExecSQL;
      DM.TBBoletosItens.Next;
    end;
    DM.TBBoletosItens.Close;

    if not LancarFluxoCaixa(DM,DM.TBBoletosBOL_VALORPAGO.AsExtended,DM.TBBoletosBOL_CONTA.Value,Vendedor,DM.TBBoletosBOL_CLIENTE.Value,0,
                            DM.TBBoletosBOL_NOME.Value,'','S','ESTORNO BOLETO '+BOL_CODIGO.ToString,'BOLETOS','BOLETO','BOL-'+BOL_CODIGO.ToString,Apelido) then
    raise Exception.Create('Não foi possível lançar a saída no fluxo de caixa.');

    //marca boleto como aberto novamente.
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update BOLETOS set BOL_STATUS=''A'', BOL_DTPAGAMENTO=null where BOL_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=BOL_CODIGO;
    DM.Query1.ExecSQL;

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    Result.AddPair('aviso','O boleto '+BOL_CODIGO.ToString+' foi estornado com sucesso.');
    DM.TBBoletos.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Cancelar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//CancelarBoleto1Click do FormBoletos. CANCELARCONTAS=S tambem cancela as contas a receber em aberto do boleto.
var
  Usuario: TJSONObject;
  BOL_CODIGO: Integer;
  CancelarContas: Boolean;
begin
  Usuario:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    CancelarContas:=San(Req.ContentFields.Field('CANCELARCONTAS').AsString,3)='S';

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(cancelar) '+BOL_CODIGO.ToString+IfThen(CancelarContas,' com as contas a receber',''));

    AbrirBoleto(DM,BOL_CODIGO);
    if DM.TBBoletosBOL_STATUS.Value='B' then raise Exception.Create('Não é possível cancelar um boleto baixado.');
    if DM.TBBoletosBOL_STATUS.Value='C' then raise Exception.Create('Este boleto já está cancelado.');

    DM.TBBoletos.Edit;
    DM.TBBoletosBOL_STATUS.Value:='C';
    PrepararBoleto(DM,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBBoletos.Post;

    if CancelarContas then
    begin
      //somente as que estão em aberto.
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('update RECEBER set REE_STATUS=''C'' where REE_STATUS=''A'' and REE_CODIGO in (select BOI_RECEBER from BOLETOSITENS where BOI_BOLETO=:boleto)');
      DM.Query1.ParamByName('boleto').AsInteger:=BOL_CODIGO;
      DM.Query1.ExecSQL;
    end;

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:exception do
    begin
      if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function CalcularJuros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//CalcularMultaEJuros1Click do FormBoletos: depois da data de juros, calcula os juros (mora mensal / 30 por dia) e a multa
//sobre o valor dos itens. No Firenet o boleto ficava em edicao para o usuario salvar; aqui ja grava.
var
  Usuario: TJSONObject;
  BOL_CODIGO, Dias: Integer;
  JurosPorDia, JurosTotal: Extended;
begin
  Usuario:=nil;
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(calcularjuros) '+BOL_CODIGO.ToString);

    AbrirBoleto(DM,BOL_CODIGO);
    ExigirAberto(DM);
    if not (DM.TBBoletosBOL_DTJUROSAPOS.Value < Date) then
    raise Exception.Create('Não há multa nem juros: os juros começam depois de '+FormatDateTime('dd/mm/yyyy',DM.TBBoletosBOL_DTJUROSAPOS.Value)+'.');

    DM.TBBoletos.Edit;
    JurosPorDia:=DM.TBBoletosBOL_MORAJUROS.AsExtended/30;
    Dias:=DaysBetween(DM.TBBoletosBOL_DTJUROSAPOS.Value,Date);
    JurosTotal:=Dias*JurosPorDia;
    DM.TBBoletosBOL_VALORJUROS.AsExtended:=(DM.TBBoletosBOL_VALORITENS.AsExtended/100.00)*JurosTotal;
    DM.TBBoletosBOL_VALORMULTA.AsExtended:=(DM.TBBoletosBOL_VALORITENS.AsExtended/100.00)*DM.TBBoletosBOL_MULTA.AsExtended;
    PrepararBoleto(DM,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBBoletos.Post;

    AbrirBoleto(DM,BOL_CODIGO);
    Result:=RetornoOK(BoletoJSON(DM));
    DM.TBBoletos.Close;

  except on ex:exception do
    begin
      if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Imprimir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//GerarBoleto do FormBoletos (frxReport10 do BoletosFast), em PDF base64.
//RECIBO: S = com recibo de entrega, N = sem; vazio = PAR_BOLETOPADRAO ('BOLETO PADRAO' = sem recibo), como o Imprimir Boleto.
var
  BOL_CODIGO: Integer;
  OpRecibo: String;
begin
  try
    BOL_CODIGO:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
    OpRecibo:=San(Req.ContentFields.Field('RECIBO').AsString,3);

    FormMain.Logar(PrefixLog+'(imprimir) '+BOL_CODIGO.ToString+' recibo '+OpRecibo);

    Result:=RetornoOK(TJSONString.Create(PDFBoleto(DM,BOL_CODIGO,OpRecibo)));

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(imprimir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function PDFBoleto(DM: TDMFirenet; Codigo: Integer; const OpRecibo: String): String;
begin
  Result:=PDFBoletos(DM,[Codigo],OpRecibo);
end;

function PDFBoletos(DM: TDMFirenet; const Codigos: TArray<Integer>; const OpRecibo: String): String;
//Codigos: os boletos que vao no mesmo PDF (GerarBoletosFast do Firenet).
//PDF (base64) do boleto: o frxReport10 do BoletosFast. Usada pelo imprimir e pelo envio por WhatsApp (Firenet.WhatsApp).
//OpRecibo: S = com recibo de entrega, N = sem; vazio = PAR_BOLETOPADRAO. Gera excecao se nao achar o boleto.
var
  FormBoletosFast: TFormBoletosFast;
  i: Integer;
  Recibo: Boolean;
  Lista: String;
begin
  Lista:='';
  for i in Codigos do
  begin
    if Lista<>'' then Lista:=Lista+',';
    Lista:=Lista+IntToStr(i);
  end;
  if Lista='' then
  raise Exception.Create('Boleto não informado.');

  if OpRecibo='S' then Recibo:=True else
  if OpRecibo='N' then Recibo:=False else
  begin
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select PAR_BOLETOPADRAO from PARAMETROS where PAR_CODIGO=1');
    DM.Query1.Open;
    Recibo:=DM.Query1.FieldByName('PAR_BOLETOPADRAO').AsString<>'BOLETO PADRAO';
    DM.Query1.Close;
  end;

  DM.TBEmpresa.Close;
  DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
  DM.TBEmpresa.Open;

  FormBoletosFast:=TFormBoletosFast.Create(nil);
  try
    //conexao da requisicao em todas as queries e transacoes do form: a do .dfm aponta para o DM de projeto,
    //que pode ser de outra empresa.
    for i:=0 to FormBoletosFast.ComponentCount-1 do
      if FormBoletosFast.Components[i] is TFDQuery then TFDQuery(FormBoletosFast.Components[i]).Connection:=DM.FDConnection1 else
      if FormBoletosFast.Components[i] is TFDTransaction then TFDTransaction(FormBoletosFast.Components[i]).Connection:=DM.FDConnection1;

    FormBoletosFast.QY10.Close;
    FormBoletosFast.QY10.SQL.Clear;
    FormBoletosFast.QY10.SQL.Add(
      'select BOL_ACEITE, BOL_CARTEIRA, BOL_CARTEIRACOD, coalesce(BOL_CEP,'''')||'' - ''||coalesce(BOL_CIDADE,'''')||'' - ''||coalesce(BOL_ESTADO,'''') as CEPCIDADEUF, '+
      'BOL_CLIENTE, iif(BOL_TIPOPESSOA=''J'',BOL_CNPJ,BOL_CPF) as CNPJCPF, BOL_CODIGO, BOL_CODIGOBARRAS, BOL_DESCVALOR, '+
      'BOL_DTCADASTRO, BOL_DTVENCIMENTO, coalesce(BOL_ENDERECO,'''')||'', ''||coalesce(BOL_NUMERO,'''')||'' - ''||coalesce(BOL_COMPLEMENTO,'''')||'' - ''||coalesce(BOL_BAIRRO,'''') as ENDERECOBAIRRO, '+
      'BOL_ESPECIE, trim(substring(BOL_ESPECIEDOC from 6 for 3)) as BOL_ESPECIEDOC, BOL_ESTADO, BOL_INSTRUCAO1, BOL_INSTRUCAO2, BOL_INSTRUCAO3, BOL_INSTRUCAO4, BOL_LINHADIGITAVEL, '+
      'BOL_LOCALPAGTO, BOL_NOME, BOL_NOSSONUMERO, BOL_OBSERVACOES, BOL_QRCODEPIX, (BOL_VALORJUROS+BOL_VALORMULTA) as MULTAJUROS, BOL_VALORTOTAL, '+
      'CON_AGENCIA, CON_BANCO, CON_CONTA, CON_CONTADIGITO, CON_CEDENTE, CON_CEDENTEDIGITO, CON_CEDENTEDOC, CON_CEDENTENOME, '+
      'coalesce(CON_AGENCIA,'''')||''-''||coalesce(CON_AGENCIADIGITO,'''')||'' / ''||coalesce(CON_CEDENTE,'''')||''-''||coalesce(CON_CEDENTEDIGITO,'''') as AGENCIACEDENTE, '+
      'coalesce(CON_AGENCIA,'''')||''-''||coalesce(CON_AGENCIADIGITO,'''')||'' / ''||coalesce(CON_CONTA,'''')||''-''||coalesce(CON_CONTADIGITO,'''') as AGENCIACONTA, '+
      'current_date as DATAATUAL from BOLETOS '+
      'left join CONTAS on BOL_CONTA=CON_CODIGO '+
      'where BOL_CODIGO in ('+Lista+')');
    FormBoletosFast.QY10.Open;
    if FormBoletosFast.QY10.IsEmpty then
    raise Exception.Create('Boleto não encontrado.');

    FormBoletosFast.CarregarImagemBanco(FormBoletosFast.QY10.FieldByName('CON_BANCO').AsInteger);
    FormBoletosFast.frxReport10.Variables['BANCO']:=QuotedStr(AT(FormBoletosFast.QY10.FieldByName('CON_BANCO').AsString,'0',3,taRight)+'-'+Modulo11(FormBoletosFast.QY10.FieldByName('CON_BANCO').AsString));
    FormBoletosFast.frxReport10.Variables['ENDERECOCEDENTE']:=QuotedStr(DM.TBEmpresaEMP_ENDERECO.Value+', '+
                                                                        DM.TBEmpresaEMP_NUMERO.Value+' - '+
                                                                        DM.TBEmpresaEMP_BAIRRO.Value+' - '+
                                                                        DM.TBEmpresaEMP_CIDADE.Value+' - '+
                                                                        DM.TBEmpresaEMP_ESTADO.Value+' - '+
                                                                        DM.TBEmpresaEMP_CEP.Value);
    if not Recibo then
    TfrxPageHeader(FormBoletosFast.frxReport10.FindObject('PageHeader1')).Visible:=False;

    Result:=ExportarRelatorioBase64(FormBoletosFast.frxReport10,FormBoletosFast.frxPDFExport1);
  finally
    FreeAndNil(FormBoletosFast);
  end;
end;

//###### RELATORIOS #######
//rel01..rel04: os relatorios do BoletosRel do Firenet, na mesma ordem e com o mesmo SQL (BitBtn1Click).
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
var
  Usuario: TJSONObject;
  FormBoletosFast: TFormBoletosFast;
  QY: TFDQuery;
  Rel: TfrxReport;
  DataInicial, DataFinal: TDate;
  TIPODATA, STATUS, CLI_NOME, CON_NOME, Where, Ordem: String;
  BOL_CLIENTE, BOL_CONTA, i: Integer;

  procedure V(const Nome, Valor: String);
  begin
    Rel.Variables[Nome]:=QuotedStr(Valor);
  end;

begin
  Usuario:=nil;
  FormBoletosFast:=nil;
  try
    {$REGION 'Variaveis'}
    DataInicial:=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal  :=Req.ContentFields.Field('datafinal').AsDate;
    TIPODATA   :=San(Req.ContentFields.Field('TIPODATA').AsString);
    STATUS     :=San(Req.ContentFields.Field('STATUS').AsString);
    BOL_CLIENTE:=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    BOL_CONTA  :=SoNumeros(Req.ContentFields.Field('BOL_CONTA').AsString);
    CLI_NOME   :=San(Req.ContentFields.Field('CLI_NOME').AsString);
    CON_NOME   :=San(Req.ContentFields.Field('CON_NOME').AsString);

    if (TIPODATA<>'CADASTRO') and (TIPODATA<>'PAGAMENTO') then TIPODATA:='VENCIMENTO';
    if STATUS='' then STATUS:='TODOS';

    if TIPODATA='CADASTRO'   then Where:='BOL_DTCADASTRO between :datainicial and :datafinal' else
    if TIPODATA='PAGAMENTO'  then Where:='BOL_DTPAGAMENTO between :datainicial and :datafinal' else
                                  Where:='BOL_DTVENCIMENTO between :datainicial and :datafinal';
    if STATUS='ABERTOS'      then Where:=Where+' and BOL_STATUS='+QuotedStr('A');
    if STATUS='BAIXADOS'     then Where:=Where+' and BOL_STATUS='+QuotedStr('B');
    if STATUS='CANCELADOS'   then Where:=Where+' and BOL_STATUS='+QuotedStr('C');
    if BOL_CLIENTE<>0        then Where:=Where+' and BOL_CLIENTE='+BOL_CLIENTE.ToString;
    if BOL_CONTA<>0          then Where:=Where+' and BOL_CONTA='+BOL_CONTA.ToString;

    //rel01/rel02 por cliente, rel03/rel04 por conta.
    if Numero<=2 then Ordem:='BOL_NOME, BOL_DTPAGAMENTO, BOL_NOME' else Ordem:='CON_NOME, BOL_DTPAGAMENTO, BOL_NOME';
    {$ENDREGION}

    FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+')');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormBoletosFast:=TFormBoletosFast.Create(nil);
    try
      //conexao da requisicao em todas as queries e transacoes do form, inclusive as de detalhe (QY02a/QY04a).
      for i:=0 to FormBoletosFast.ComponentCount-1 do
        if FormBoletosFast.Components[i] is TFDQuery then TFDQuery(FormBoletosFast.Components[i]).Connection:=DM.FDConnection1 else
        if FormBoletosFast.Components[i] is TFDTransaction then TFDTransaction(FormBoletosFast.Components[i]).Connection:=DM.FDConnection1;

      QY :=FormBoletosFast.FindComponent('QY'+Format('%.2d',[Numero])) as TFDQuery;
      Rel:=FormBoletosFast.FindComponent('frxReport'+Numero.ToString) as TfrxReport;
      QY.Close;
      QY.SQL.Clear;
      QY.SQL.Add(
        'select BOL_CODIGO, BOL_CLIENTE, BOL_NOME, BOL_DTCADASTRO, BOL_DTVENCIMENTO, BOL_DTPAGAMENTO, '+
        'BOL_VALORITENS, BOL_VALORTOTAL, BOL_VALORPAGO, BOL_CONTA, CON_NOME from BOLETOS '+
        'left join CONTAS on BOL_CONTA=CON_CODIGO '+
        'where '+Where+' '+
        'order by '+Ordem);
      QY.ParamByName('datainicial').AsDate:=DataInicial;
      QY.ParamByName('datafinal').AsDate:=DataFinal;
      QY.Open;
      if Numero=2 then FormBoletosFast.QY02a.Open;
      if Numero=4 then FormBoletosFast.QY04a.Open;

      case Numero of
        01: V('TITULO','Boletos por Cliente');
        02: V('TITULO','Boletos por Cliente com Itens');
        03: V('TITULO','Boletos por Conta');
        04: V('TITULO','Boletos por Conta com Itens');
      end;
      CarregarLogoSVGFast(DM,Rel);
      V('USUARIO',Usuario.GetValue<String>('USU_APELIDO'));
      V('HEADER1',DM.TBEmpresaEMP_NOME.Value);
      V('HEADER2',DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      V('HEADER3',DM.TBEmpresaEMP_CNPJ.Value);
      V('DATAINICIAL',DateToStr(DataInicial));
      V('DATAFINAL',DateToStr(DataFinal));
      V('DATA',TIPODATA);
      V('STATUS',STATUS);
      V('CLI_CODIGO',IfThen(BOL_CLIENTE<>0,BOL_CLIENTE.ToString,''));
      V('CLI_NOME',CLI_NOME);
      V('CON_CODIGO',IfThen(BOL_CONTA<>0,BOL_CONTA.ToString,''));
      V('CON_NOME',CON_NOME);

      Result:=RetornoOK(TJSONString.Create(ExportarRelatorioBase64(Rel,FormBoletosFast.frxPDFExport1)));
    finally
      FreeAndNil(FormBoletosFast);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

//###### AUXILIARES #######

procedure AbrirBoleto(DM: TDMFirenet; Codigo: Integer);
begin
  DM.TBBoletos.Close;
  DM.TBBoletos.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBBoletos.Open;
  if DM.TBBoletos.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

procedure AbrirItens(DM: TDMFirenet; Codigo: Integer);
//no Firenet a TBBoletosItens e detalhe da TBBoletos (MasterSource); aqui o parametro e passado a mao.
begin
  DM.TBBoletosItens.Close;
  DM.TBBoletosItens.ParamByName('BOL_CODIGO').AsInteger:=Codigo;
  DM.TBBoletosItens.Open;
end;

procedure ExigirAberto(DM: TDMFirenet);
//AfterEdit da TBBoletos do Firenet.
begin
  if (DM.TBBoletosBOL_STATUS.Value='B') or (DM.TBBoletosBOL_STATUS.Value='C') then
  raise Exception.Create('Não é possível alterar um boleto já baixado ou cancelado.');
end;

procedure SetarCliente(DM: TDMFirenet; Cliente: Integer);
//DBEdit5Exit do FormBoletos: copia o nome, o documento e o endereco do cliente para o boleto.
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select CLI_BAIRRO, CLI_CEP, CLI_CIDADE, CLI_CNPJ, CLI_COMPLEMENTO, CLI_CPF, CLI_ENDERECO, CLI_ESTADO, CLI_NOME, '+
    'CLI_NUMERO, CLI_TIPOPESSOA from CLIENTES where CLI_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Cliente;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Cliente não encontrado.');

  DM.TBBoletosBOL_CLIENTE.Value:=Cliente;
  DM.TBBoletosBOL_BAIRRO.AsString:=DM.Query1.FieldByName('CLI_BAIRRO').AsString;
  DM.TBBoletosBOL_CEP.AsString:=DM.Query1.FieldByName('CLI_CEP').AsString;
  DM.TBBoletosBOL_CIDADE.AsString:=DM.Query1.FieldByName('CLI_CIDADE').AsString;
  DM.TBBoletosBOL_CNPJ.AsString:=DM.Query1.FieldByName('CLI_CNPJ').AsString;
  DM.TBBoletosBOL_COMPLEMENTO.AsString:=DM.Query1.FieldByName('CLI_COMPLEMENTO').AsString;
  DM.TBBoletosBOL_CPF.AsString:=DM.Query1.FieldByName('CLI_CPF').AsString;
  DM.TBBoletosBOL_ENDERECO.AsString:=DM.Query1.FieldByName('CLI_ENDERECO').AsString;
  DM.TBBoletosBOL_ESTADO.AsString:=DM.Query1.FieldByName('CLI_ESTADO').AsString;
  DM.TBBoletosBOL_NOME.AsString:=DM.Query1.FieldByName('CLI_NOME').AsString;
  DM.TBBoletosBOL_NUMERO.AsString:=DM.Query1.FieldByName('CLI_NUMERO').AsString;
  DM.TBBoletosBOL_TIPOPESSOA.AsString:=DM.Query1.FieldByName('CLI_TIPOPESSOA').AsString;
  DM.Query1.Close;
end;

procedure SetarConta(DM: TDMFirenet; Conta: Integer);
//DBEdit15Exit do FormBoletos, so a parte que nao e digitada: convenio, tipo de desconto e os dados do banco/agencia/cedente
//(campos do join, que o PrepararBoleto usa). Os demais padroes da conta a tela traz pela op conta e manda no GravarCampos.
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select CON_CONVENIO, CON_DESCONTOTIPO, BAN_NOME, CON_AGENCIA, CON_AGENCIADIGITO, CON_BANCO, CON_CEDENTE, '+
    'CON_CEDENTEDIGITO, CON_CEDENTENOME, CON_CONTA, CON_CONTADIGITO, CON_NOME, CON_NOSSONUMDIGITOS, CON_NOSSONUMFORMATAR, CON_TIPOCOBRANCA, '+
    'CON_VALORBOLETO from CONTAS left join BANCOS on CON_BANCO=BAN_CODIGO where CON_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Conta;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');

  DM.TBBoletosBOL_CONTA.Value:=Conta;
  DM.TBBoletosBOL_CONVENIO.AsString:=DM.Query1.FieldByName('CON_CONVENIO').AsString;
  DM.TBBoletosBOL_DESCONTOTIPO.AsString:=DM.Query1.FieldByName('CON_DESCONTOTIPO').AsString;
  DM.TBBoletosBAN_NOME.AsString:=DM.Query1.FieldByName('BAN_NOME').AsString;
  DM.TBBoletosCON_AGENCIA.AsString:=DM.Query1.FieldByName('CON_AGENCIA').AsString;
  DM.TBBoletosCON_AGENCIADIGITO.AsString:=DM.Query1.FieldByName('CON_AGENCIADIGITO').AsString;
  DM.TBBoletosCON_BANCO.AsString:=DM.Query1.FieldByName('CON_BANCO').AsString;
  DM.TBBoletosCON_CEDENTE.AsString:=DM.Query1.FieldByName('CON_CEDENTE').AsString;
  DM.TBBoletosCON_CEDENTEDIGITO.AsString:=DM.Query1.FieldByName('CON_CEDENTEDIGITO').AsString;
  DM.TBBoletosCON_CEDENTENOME.AsString:=DM.Query1.FieldByName('CON_CEDENTENOME').AsString;
  DM.TBBoletosCON_CONTA.AsString:=DM.Query1.FieldByName('CON_CONTA').AsString;
  DM.TBBoletosCON_CONTADIGITO.AsString:=DM.Query1.FieldByName('CON_CONTADIGITO').AsString;
  DM.TBBoletosCON_NOME.AsString:=DM.Query1.FieldByName('CON_NOME').AsString;
  DM.TBBoletosCON_NOSSONUMDIGITOS.AsString:=DM.Query1.FieldByName('CON_NOSSONUMDIGITOS').AsString;
  DM.TBBoletosCON_NOSSONUMFORMATAR.AsString:=DM.Query1.FieldByName('CON_NOSSONUMFORMATAR').AsString;
  DM.TBBoletosCON_TIPOCOBRANCA.AsString:=DM.Query1.FieldByName('CON_TIPOCOBRANCA').AsString;
  DM.TBBoletosCON_VALORBOLETO.AsString:=DM.Query1.FieldByName('CON_VALORBOLETO').AsString;
  DM.Query1.Close;

  //esses campos sao gerados no PrepararBoleto, mas para o banco inter não... banco inter gera no envio do boleto.
  DM.TBBoletosBOL_NOSSONUMERO.Clear;
  DM.TBBoletosBOL_CODIGOBARRAS.Clear;
  DM.TBBoletosBOL_LINHADIGITAVEL.Clear;
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest);
//campos digitados no FormBoletos (os que nao tem TabStop=False), com a TBBoletos em Insert/Edit.

  function Campo(const Nome: String): String;
  begin
    Result:=Req.ContentFields.Field(Nome).AsString;
  end;

  procedure Texto(Field: TField; Padrao: Integer = 1);
  //texto limitado ao tamanho do campo. Padrao 0 do San nas instrucoes e observacoes (mantem virgula, dois-pontos etc.).
  begin
    if Field.DataType=ftMemo then
    Field.AsString:=San(Campo(Field.FieldName),Padrao) else
    Field.AsString:=Copy(San(Campo(Field.FieldName),Padrao),1,Field.Size);
  end;

  procedure Inteiro(Field: TField);
  begin
    if Trim(Campo(Field.FieldName))='' then Field.Clear else
    Field.AsInteger:=SoNumeros(Campo(Field.FieldName));
  end;

  procedure Valor(Field: TField);
  begin
    if Trim(Campo(Field.FieldName))='' then Field.AsExtended:=0 else
    Field.AsExtended:=Req.ContentFields.Field(Field.FieldName).AsExtended;
  end;

  procedure Dt(Field: TField);
  begin
    if Trim(Campo(Field.FieldName))='' then Field.Clear else
    Field.AsDateTime:=Req.ContentFields.Field(Field.FieldName).AsDate;
  end;

begin
  if Trim(Campo('BOL_DTVENCIMENTO'))='' then
  raise Exception.Create('Informe a data de vencimento.');

  //geral.
  Dt(DM.TBBoletosBOL_DTVENCIMENTO);
  Valor(DM.TBBoletosBOL_VALORBOLETO);
  Texto(DM.TBBoletosBOL_ACEITE,3);
  Texto(DM.TBBoletosBOL_CARTEIRA);
  Inteiro(DM.TBBoletosBOL_CARTEIRACOD);
  Texto(DM.TBBoletosBOL_ESPECIE);
  Texto(DM.TBBoletosBOL_ESPECIEDOC);
  Inteiro(DM.TBBoletosBOL_MODALIDADE);
  Dt(DM.TBBoletosBOL_DTJUROSAPOS);
  Valor(DM.TBBoletosBOL_MORAJUROS);
  Texto(DM.TBBoletosBOL_MORACODIGO);
  Texto(DM.TBBoletosBOL_MORATIPO);
  Valor(DM.TBBoletosBOL_MULTA);
  Texto(DM.TBBoletosBOL_MULTATIPO);
  Inteiro(DM.TBBoletosBOL_DIASPROTESTO);
  Inteiro(DM.TBBoletosBOL_PROTESTOCODIGO);
  Texto(DM.TBBoletosBOL_PROTESTOTIPO);
  Inteiro(DM.TBBoletosBOL_DIASBAIXA);
  Inteiro(DM.TBBoletosBOL_BAIXACODIGO);
  //instrucoes, local de pagamento e desconto.
  Texto(DM.TBBoletosBOL_INSTRUCAO1,0);
  Texto(DM.TBBoletosBOL_INSTRUCAO2,0);
  Texto(DM.TBBoletosBOL_INSTRUCAO3,0);
  Texto(DM.TBBoletosBOL_INSTRUCAO4,0);
  Texto(DM.TBBoletosBOL_INSTRUCAO5,0);
  Texto(DM.TBBoletosBOL_LOCALPAGTO,0);
  Texto(DM.TBBoletosBOL_OBSERVACOES,0);
  Texto(DM.TBBoletosBOL_DESCTIPO);
  Valor(DM.TBBoletosBOL_DESCPORC);
  Valor(DM.TBBoletosBOL_DESCVALOR);
  Dt(DM.TBBoletosBOL_DTDESCONTO);

  //DBEdit10Exit: sem data de juros, vale o vencimento (o PrepararBoleto tambem faz).
  if DM.TBBoletosBOL_DTJUROSAPOS.IsNull then
  DM.TBBoletosBOL_DTJUROSAPOS.Value:=DM.TBBoletosBOL_DTVENCIMENTO.Value;

  if (DM.TBBoletosBOL_DIASBAIXA.IsNull) then DM.TBBoletosBOL_DIASBAIXA.Value:=0;
  if (DM.TBBoletosBOL_DIASPROTESTO.IsNull) then DM.TBBoletosBOL_DIASPROTESTO.Value:=0;
end;

procedure Recalcular(DM: TDMFirenet; Codigo: Integer; const Apelido: String);
//CalcularTotaisBoleto(True) do Firenet: totais, nosso numero, barras e linha digitavel de novo.
begin
  AbrirBoleto(DM,Codigo);
  DM.TBBoletos.Edit;
  PrepararBoleto(DM,Apelido);
  DM.TBBoletos.Post;
end;

function VendedorTela(DM: TDMFirenet; Req: THorseRequest): Integer;
//VENDEDOR da tela ou, sem ele, o vendedor do usuario logado (DM.UsuarioVendedor do Firenet). 0 = nenhum dos dois.
begin
  Result:=SoNumeros(Req.ContentFields.Field('VENDEDOR').AsString);
  if Result=0 then
  Result:=VendedorUsuario(DM,Req);
end;

function VendedorBaixa(DM: TDMFirenet; Req: THorseRequest): Integer;
//vendedor do lancamento no fluxo de caixa (CAI_VENDEDOR e obrigatorio). No Firenet e o vendedor do usuario; aqui vale o
//VENDEDOR da tela, depois o do usuario logado e, sem os dois, o vendedor da primeira conta a receber do boleto.
//Precisa da TBBoletosItens aberta.
begin
  Result:=VendedorTela(DM,Req);
  if Result=0 then
  begin
    DM.TBBoletosItens.First;
    if not DM.TBBoletosItens.IsEmpty then
    Result:=DM.TBBoletosItensREE_VENDEDOR.Value;
  end;
  if Result=0 then
  raise Exception.Create('Informe o vendedor do lançamento no fluxo de caixa.');
end;

function BoletoJSON(DM: TDMFirenet): TJSONObject;
//registro + itens. Sem as credenciais da API do banco (CON_CLIENTID, CON_CLIENTSECRET e CON_KEYUSER), que vem no join.
begin
  Result:=DM.TBBoletos.ToJSONObject;
  Result.RemovePair('CON_CLIENTID').Free;
  Result.RemovePair('CON_CLIENTSECRET').Free;
  Result.RemovePair('CON_KEYUSER').Free;

  AbrirItens(DM,DM.TBBoletosBOL_CODIGO.Value);
  Result.AddPair('ITENS',DM.TBBoletosItens.ToJSONArray);
  DM.TBBoletosItens.Close;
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
