//Atualizacoes:
//2026.12.01 - Criada a partir do FormBoletosAPIRegistro do Firenet: registro, consulta de pagamentos (baixa automatica), detalhe,
//             cancelamento e PDF dos boletos pela API do banco. Cada banco fica na sua unit (BoletosAPIInter); por enquanto so o Inter.
//2026.12.01 - Sicoob (BoletosAPISicoob): registrar, detalhar, cancelar (baixa no banco), liquidar (boletos marcados) e PDF.
//2026.12.01 - Sicredi (BoletosAPISicredi): as mesmas operacoes do Sicoob.
//2026.12.01 - Banco do Brasil (BoletosAPIBB): registrar, detalhar, cancelar (baixa no banco) e liquidar (boletos marcados). Sem PDF.
//2026.12.01 - Ailos (BoletosAPIAilos): op autorizar (login do cooperado na Ailos) e rota publica /ailos/callback; registrar, detalhar
//             e liquidar (boletos marcados). A Ailos nao tem baixa/cancelamento nem PDF pela API.
//2026.12.01 - Santander, Itau, Bradesco e C6 (BoletosAPISantander/Itau/Bradesco/C6, sobre a BoletosAPIBase): registrar, detalhar,
//             cancelar (baixa no banco) e liquidar (boletos marcados). Sem PDF. O 'registrado' do listar vale para todos (P so no Inter).
//2026.12.02 - Liquidar: sem o VENDEDOR da tela, o fluxo de caixa usa o vendedor do usuario logado (USE_VENDEDOR), antes do da conta a receber.
//2026.12.02 - Callback da Ailos em URL_SITE + api/ailos/callback (o Phill fica atras do proxy em /api).
unit Firenet.BoletosAPI;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
procedure CallbackAilos(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Executar(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
function PDF(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Autorizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.BOLETOSAPI: ';
  MaximoBoletos=200;

implementation
uses System.Classes, System.StrUtils, Acessos, Funcoes, BoletosComum, BoletosAPIInter, BoletosAPISicoob, BoletosAPISicredi, BoletosAPIBB, BoletosAPIAilos,
  BoletosAPIBase, BoletosAPISantander, BoletosAPIItau, BoletosAPIBradesco, BoletosAPIC6, FuncoesFirenet;

function DadosConta(DM: TDMFirenet; Conta: Integer; const Empresa: String): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/boletosapi', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar (boletos da conta) e parametros (conta padrao).
  RegistrarFuncao('firenet/boletosapi','registrar','Boletos - API do banco','Registrar boletos');
  RegistrarFuncao('firenet/boletosapi','liquidar', 'Boletos - API do banco','Consultar pagamentos e baixar');
  RegistrarFuncao('firenet/boletosapi','detalhar', 'Boletos - API do banco','Detalhar boletos');
  RegistrarFuncao('firenet/boletosapi','cancelar', 'Boletos - API do banco','Cancelar boletos no banco');
  RegistrarFuncao('firenet/boletosapi','pdf',      'Boletos - API do banco','PDF do boleto do banco');
  RegistrarFuncao('firenet/boletosapi','autorizar','Boletos - API do banco','Autorizar conta na Ailos');
  //rota publica (sem token): a Ailos devolve aqui o token do cooperado depois do login (GET pelo navegador ou POST).
  THorse.Post('/ailos/callback', CallbackAilos);
  THorse.Get('/ailos/callback', CallbackAilos);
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

      if Operacao='listar'     then Res.Send( Listar(DM,Req)              ).Status(200) else
      if Operacao='parametros' then Res.Send( Parametros(DM,Req)          ).Status(200) else
      if Operacao='registrar'  then Res.Send( Executar(DM,Req,Operacao)   ).Status(200) else
      if Operacao='liquidar'   then Res.Send( Executar(DM,Req,Operacao)   ).Status(200) else
      if Operacao='detalhar'   then Res.Send( Executar(DM,Req,Operacao)   ).Status(200) else
      if Operacao='cancelar'   then Res.Send( Executar(DM,Req,Operacao)   ).Status(200) else
      if Operacao='pdf'        then Res.Send( PDF(DM,Req)                 ).Status(200) else
      if Operacao='autorizar'  then Res.Send( Autorizar(DM,Req)           ).Status(200) else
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

procedure CallbackAilos(Req: THorseRequest; Res: THorseResponse; Next: TProc);
//rota publica (sem token): a Ailos chama depois que o usuario faz o login do botao Autorizar Ailos, com {"state","code"}.
//O code e o token do cooperado; o state diz de qual empresa/conta e o pedido (BoletosAPIAilos).
var
  JSON: TJSONValue;
  State, Code: String;
  Retorno: TJSONObject;
begin
  State:='';
  Code:='';
  JSON:=TJSONObject.ParseJSONValue(Req.Body);
  try
    if JSON is TJSONObject then
    begin
      if TJSONObject(JSON).GetValue('state')<>nil then State:=TJSONObject(JSON).GetValue('state').Value;
      if TJSONObject(JSON).GetValue('code')<>nil then Code:=TJSONObject(JSON).GetValue('code').Value;
    end;
  finally
    JSON.Free;
  end;
  if State='' then State:=Req.ContentFields.Field('state').AsString;
  if Code='' then Code:=Req.ContentFields.Field('code').AsString;
  if State='' then State:=Req.Query.Field('state').AsString;
  if Code='' then Code:=Req.Query.Field('code').AsString;

  //redirecionamento do navegador (GET): responde uma pagina simples em vez de JSON.
  if SameText(Req.RawWebRequest.Method,'GET') then
  begin
    if ReceberCallbackAilos(State,Code) then
    begin
      FormMain.Logar(PrefixLog+'(ailos/callback) autorização recebida.');
      Res.ContentType('text/html; charset=utf-8').Send('<html><body style="font-family:sans-serif"><h3>Autorização da Ailos concluída.</h3>'+
        '<p>Pode fechar esta janela e voltar ao Angus.</p></body></html>').Status(200);
    end else
    begin
      FormMain.Logar(PrefixLog+'(ailos/callback) state inválido ou vencido.');
      Res.ContentType('text/html; charset=utf-8').Send('<html><body style="font-family:sans-serif"><h3>Autorização inválida ou vencida.</h3>'+
        '<p>Volte ao Angus e use o botão Autorizar Ailos de novo.</p></body></html>').Status(400);
    end;
    Exit;
  end;

  Retorno:=TJSONObject.Create;
  if ReceberCallbackAilos(State,Code) then
  begin
    FormMain.Logar(PrefixLog+'(ailos/callback) autorização recebida.');
    Res.Send<TJSONObject>(Retorno).Status(200);
  end else
  begin
    FormMain.Logar(PrefixLog+'(ailos/callback) state inválido ou vencido.');
    Retorno.AddPair('erro','state inválido ou vencido');
    Res.Send<TJSONObject>(Retorno).Status(400);
  end;
end;

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//PngBitBtn6Click do FormBoletosAPIRegistro: boletos da conta no periodo, sem paginacao (a tela seleciona varios).
//NAOREGISTRADOS=S traz so os que ainda nao tem o Pix (BOL_QRCODEPIX) nem o identificador do banco (BOL_CODIGOSOLICITACAO; no Inter,
//o identificador sem o Pix e registro pendente).
var
  Conta, Cliente: Integer;
  TIPODATA, STATUS, Where: String;
begin
  try
    Conta  :=SoNumeros(Req.ContentFields.Field('CON_CODIGO').AsString);
    Cliente:=SoNumeros(Req.ContentFields.Field('BOL_CLIENTE').AsString);
    TIPODATA:=San(Req.ContentFields.Field('TIPODATA').AsString);
    STATUS  :=San(Req.ContentFields.Field('STATUS').AsString);
    if Conta=0 then
    raise Exception.Create('Informe a conta.');
    if (Req.ContentFields.Field('datainicial').AsString='') or (Req.ContentFields.Field('datafinal').AsString='') then
    raise Exception.Create('Informe as datas inicial e final.');

    FormMain.Logar(PrefixLog+'(listar) conta '+Conta.ToString);

    Where:='BOL_CONTA=:conta';
    if TIPODATA='CADASTRO'   then Where:=Where+' and BOL_DTCADASTRO between :datainicial and :datafinal' else
    if TIPODATA='PAGAMENTO'  then Where:=Where+' and BOL_DTPAGAMENTO between :datainicial and :datafinal' else
    Where:=Where+' and BOL_DTVENCIMENTO between :datainicial and :datafinal';
    if STATUS='ABERTOS'    then Where:=Where+' and BOL_STATUS=''A''' else
    if STATUS='BAIXADOS'   then Where:=Where+' and BOL_STATUS=''B''' else
    if STATUS='CANCELADOS' then Where:=Where+' and BOL_STATUS=''C''';
    if Cliente<>0 then Where:=Where+' and BOL_CLIENTE='+Cliente.ToString;
    if San(Req.ContentFields.Field('NAOREGISTRADOS').AsString,3)='S' then
    Where:=Where+' and coalesce(BOL_QRCODEPIX,'''')='''' and not (coalesce(BOL_CODIGOSOLICITACAO,'''')<>'''' and (select CON_BANCO from CONTAS where CON_CODIGO=BOL_CONTA)<>77)';

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select BOL_CODIGO, BOL_CLIENTE, BOL_NOME, BOL_DTCADASTRO, BOL_DTVENCIMENTO, BOL_DTPAGAMENTO, BOL_VALORTOTAL, BOL_VALORPAGO, '+
      'BOL_STATUS, BOL_NOSSONUMERO, BOL_CODIGOSOLICITACAO, '+
      'case when coalesce(BOL_QRCODEPIX,'''')<>'''' then ''S'' when coalesce(BOL_CODIGOSOLICITACAO,'''')<>'''' then iif((select CON_BANCO from CONTAS where CON_CODIGO=BOL_CONTA)=77,''P'',''S'') else ''N'' end as REGISTRADO '+
      'from BOLETOS where '+Where+' order by BOL_NOME, BOL_DTVENCIMENTO');
    DM.Query1.ParamByName('conta').AsInteger:=Conta;
    DM.Query1.ParamByName('datainicial').AsDate:=Req.ContentFields.Field('datainicial').AsDate;
    DM.Query1.ParamByName('datafinal').AsDate:=Req.ContentFields.Field('datafinal').AsDate;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('contador',DM.Query1.RecordCount);
    Result.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result.AddPair('CONTA',DadosConta(DM,Conta,San(Req.ContentFields.Field('empresa').AsString)));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormCreate do FormBoletosAPIRegistro: a conta padrao (PAR_CONTAPADRAO) ja vem selecionada.
var Conta: Integer;
begin
  try
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select PAR_CONTAPADRAO from PARAMETROS where PAR_CODIGO=1');
    DM.Query1.Open;
    Conta:=DM.Query1.Fields[0].AsInteger;
    DM.Query1.Close;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    if Conta<>0 then
    Result.AddPair('msg',DadosConta(DM,Conta,San(Req.ContentFields.Field('empresa').AsString))) else
    Result.AddPair('msg',TJSONObject.Create);
  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Executar(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//registrar, detalhar e cancelar: os boletos marcados (CODIGOS=1,2,3). liquidar: no Inter, as cobrancas do periodo no banco;
//no Sicoob, no Sicredi e no BB, os boletos marcados (consulta um a um, como o Firenet).
//Devolve a lista de resultados (msg) e o log das chamadas ao banco (LOG), como as abas do FormBoletosAPIRegistro.
var
  Usuario: TJSONObject;
  Resultados: TJSONArray;
  Log: TStringList;
  Inter: TInterAPI;
  Sicoob: TSicoobAPI;
  Sicredi: TSicrediAPI;
  BB: TBBAPI;
  Ailos: TAilosAPI;
  Outro: TBancoAPI; //Santander, Itau, Bradesco e C6 (BoletosAPIBase).
  Conta, Banco, Codigo, Vendedor, Quantidade: Integer;
  Codigos: TArray<String>;
  Item, Apelido: String;
begin
  Usuario:=nil;
  Resultados:=nil;
  Log:=nil;
  Inter:=nil;
  Sicoob:=nil;
  Sicredi:=nil;
  BB:=nil;
  Ailos:=nil;
  Outro:=nil;
  try
    try
      Conta:=SoNumeros(Req.ContentFields.Field('CON_CODIGO').AsString);
      if Conta=0 then
      raise Exception.Create('Informe a conta.');

      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('select CON_BANCO from CONTAS where CON_CODIGO=:codigo');
      DM.Query1.ParamByName('codigo').AsInteger:=Conta;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then
      raise Exception.Create('Conta não encontrada.');
      Banco:=DM.Query1.Fields[0].AsInteger;
      DM.Query1.Close;

      if (Banco<>BANCO_INTER) and (Banco<>BANCO_SICOOB) and (Banco<>BANCO_SICREDI) and (Banco<>BANCO_BB) and (Banco<>BANCO_AILOS) and
         (Banco<>BANCO_SANTANDER) and (Banco<>BANCO_ITAU) and (Banco<>BANCO_BRADESCO) and (Banco<>BANCO_C6) then
      raise Exception.Create('A API do banco '+Format('%.3d',[Banco])+' ainda não está disponível no Angus. Bancos disponíveis: 001 - Banco do Brasil, '+
        '033 - Santander, 077 - Banco Inter, 085 - Ailos, 237 - Bradesco, 336 - C6 Bank, 341 - Itaú, 748 - Sicredi e 756 - Sicoob.');
      if (Banco=BANCO_AILOS) and (Operacao='cancelar') then
      raise Exception.Create('A Ailos não permite baixar nem cancelar o boleto pela API. Faça pelo internet banking da cooperativa.');

      Usuario:=GetUserFromToken(Req);
      Apelido:=Usuario.GetValue<String>('USU_APELIDO');

      FormMain.Logar(PrefixLog+'('+Operacao+') conta '+Conta.ToString);

      Resultados:=TJSONArray.Create;
      Log:=TStringList.Create;
      if Banco=BANCO_INTER then
      Inter:=TInterAPI.Create(DM,Conta,Log) else
      if Banco=BANCO_SICREDI then
      Sicredi:=TSicrediAPI.Create(DM,Conta,Log) else
      if Banco=BANCO_BB then
      BB:=TBBAPI.Create(DM,Conta,Log) else
      if Banco=BANCO_AILOS then
      Ailos:=TAilosAPI.Create(DM,San(Req.ContentFields.Field('empresa').AsString),Conta,Log) else
      if Banco=BANCO_SANTANDER then
      Outro:=TSantanderAPI.Create(DM,Conta,Log) else
      if Banco=BANCO_ITAU then
      Outro:=TItauAPI.Create(DM,Conta,Log) else
      if Banco=BANCO_BRADESCO then
      Outro:=TBradescoAPI.Create(DM,Conta,Log) else
      if Banco=BANCO_C6 then
      Outro:=TC6API.Create(DM,Conta,Log) else
      Sicoob:=TSicoobAPI.Create(DM,Conta,Log);

      //vendedor do lancamento no fluxo de caixa: o da tela, o do usuario logado ou, sem os dois, o da primeira conta a receber de cada boleto.
      Vendedor:=SoNumeros(Req.ContentFields.Field('VENDEDOR').AsString);
      if Vendedor=0 then Vendedor:=VendedorUsuario(DM,Req);

      if (Operacao='liquidar') and Assigned(Inter) then
      begin
        if (Req.ContentFields.Field('datainicial').AsString='') or (Req.ContentFields.Field('datafinal').AsString='') then
        raise Exception.Create('Informe as datas inicial e final.');
        Inter.Liquidar(San(Req.ContentFields.Field('TIPODATA').AsString),Req.ContentFields.Field('datainicial').AsDate,
                       Req.ContentFields.Field('datafinal').AsDate,Vendedor,Apelido,Resultados);
      end else
      begin
        Codigos:=SplitString(Req.ContentFields.Field('CODIGOS').AsString,',');
        Quantidade:=0;
        for Item in Codigos do
        if StrToIntDef(Trim(Item),0)>0 then Inc(Quantidade);
        if Quantidade=0 then
        raise Exception.Create('Nenhum boleto selecionado.');
        if Quantidade>MaximoBoletos then
        raise Exception.Create('Selecione no máximo '+MaximoBoletos.ToString+' boletos de cada vez.');

        for Item in Codigos do
        begin
          Codigo:=StrToIntDef(Trim(Item),0);
          if Codigo<=0 then Continue;
          if Assigned(Inter) then
          begin
            if Operacao='registrar' then Inter.Registrar(Codigo,Resultados) else
            if Operacao='detalhar'  then Inter.Detalhar(Codigo,Resultados) else
            if Operacao='cancelar'  then Inter.Cancelar(Codigo,'CANCELADO PELO BENEFICIARIO',Resultados);
          end else
          if Assigned(Outro) then
          begin
            if Operacao='registrar' then Outro.Registrar(Codigo,Resultados) else
            if Operacao='detalhar'  then Outro.Detalhar(Codigo,Resultados) else
            if Operacao='cancelar'  then Outro.Cancelar(Codigo,Resultados) else
            if Operacao='liquidar'  then Outro.Liquidar(Codigo,Vendedor,Apelido,Resultados);
          end else
          if Assigned(Ailos) then
          begin
            if Operacao='registrar' then Ailos.Registrar(Codigo,Resultados) else
            if Operacao='detalhar'  then Ailos.Detalhar(Codigo,Resultados) else
            if Operacao='liquidar'  then Ailos.Liquidar(Codigo,Vendedor,Apelido,Resultados);
          end else
          if Assigned(BB) then
          begin
            if Operacao='registrar' then BB.Registrar(Codigo,Resultados) else
            if Operacao='detalhar'  then BB.Detalhar(Codigo,Resultados) else
            if Operacao='cancelar'  then BB.Cancelar(Codigo,Resultados) else
            if Operacao='liquidar'  then BB.Liquidar(Codigo,Vendedor,Apelido,Resultados);
          end else
          if Assigned(Sicredi) then
          begin
            if Operacao='registrar' then Sicredi.Registrar(Codigo,Resultados) else
            if Operacao='detalhar'  then Sicredi.Detalhar(Codigo,Resultados) else
            if Operacao='cancelar'  then Sicredi.Cancelar(Codigo,Resultados) else
            if Operacao='liquidar'  then Sicredi.Liquidar(Codigo,Vendedor,Apelido,Resultados);
          end else
          begin
            if Operacao='registrar' then Sicoob.Registrar(Codigo,Resultados) else
            if Operacao='detalhar'  then Sicoob.Detalhar(Codigo,Resultados) else
            if Operacao='cancelar'  then Sicoob.Cancelar(Codigo,Resultados) else
            if Operacao='liquidar'  then Sicoob.Liquidar(Codigo,Vendedor,Apelido,Resultados);
          end;
        end;
      end;

      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Resultados);
      Resultados:=nil; //agora e do Result.
      Result.AddPair('LOG',Log.Text);
    finally
      FreeAndNil(Inter); //apaga os arquivos temporarios do certificado.
      FreeAndNil(Sicoob);
      FreeAndNil(Sicredi);
      FreeAndNil(BB);
      FreeAndNil(Ailos);
      FreeAndNil(Outro);
      FreeAndNil(Log);
      FreeAndNil(Resultados);
      FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function PDF(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//PDF do boleto gerado pelo banco, em base64.
var
  Log: TStringList;
  Inter: TInterAPI;
  Sicoob: TSicoobAPI;
  Sicredi: TSicrediAPI;
  Conta, Codigo: Integer;
  Arquivo: String;
begin
  Log:=nil;
  Inter:=nil;
  Sicoob:=nil;
  Sicredi:=nil;
  try
    try
      Conta:=SoNumeros(Req.ContentFields.Field('CON_CODIGO').AsString);
      Codigo:=SoNumeros(Req.ContentFields.Field('BOL_CODIGO').AsString);
      if Conta=0 then raise Exception.Create('Informe a conta.');
      if Codigo=0 then raise Exception.Create('Selecione um boleto.');

      FormMain.Logar(PrefixLog+'(pdf) '+Codigo.ToString);

      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('select CON_BANCO from CONTAS where CON_CODIGO=:codigo');
      DM.Query1.ParamByName('codigo').AsInteger:=Conta;
      DM.Query1.Open;
      if DM.Query1.Fields[0].AsInteger=BANCO_BB then
      raise Exception.Create('O Banco do Brasil não gera o PDF do boleto pela API. Use o Imprimir do cadastro de boletos.');
      if DM.Query1.Fields[0].AsInteger=BANCO_AILOS then
      raise Exception.Create('A Ailos não gera o PDF do boleto pela API. Use o Imprimir do cadastro de boletos.');
      if (DM.Query1.Fields[0].AsInteger=BANCO_SANTANDER) or (DM.Query1.Fields[0].AsInteger=BANCO_ITAU) or
         (DM.Query1.Fields[0].AsInteger=BANCO_BRADESCO) or (DM.Query1.Fields[0].AsInteger=BANCO_C6) then
      raise Exception.Create('O PDF do boleto pela API deste banco não foi implementado. Use o Imprimir do cadastro de boletos.');
      if DM.Query1.Fields[0].AsInteger=BANCO_SICOOB then
      begin
        DM.Query1.Close;
        Log:=TStringList.Create;
        Sicoob:=TSicoobAPI.Create(DM,Conta,Log);
        Arquivo:=Sicoob.PDF(Codigo);
      end else
      if DM.Query1.Fields[0].AsInteger=BANCO_SICREDI then
      begin
        DM.Query1.Close;
        Log:=TStringList.Create;
        Sicredi:=TSicrediAPI.Create(DM,Conta,Log);
        Arquivo:=Sicredi.PDF(Codigo);
      end else
      begin
        DM.Query1.Close;
        Log:=TStringList.Create;
        Inter:=TInterAPI.Create(DM,Conta,Log); //gera excecao se a conta nao for do Inter.
        Arquivo:=Inter.PDF(Codigo);
      end;
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Arquivo);
    finally
      FreeAndNil(Inter);
      FreeAndNil(Sicoob);
      FreeAndNil(Sicredi);
      FreeAndNil(Log);
    end;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Autorizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//botao Autorizar Ailos: devolve a URL de login da Ailos (msg). O usuario entra com a cooperativa, a conta e a senha, e a
//Ailos chama o callback publico do Phill (URL_SITE + ailos/callback). A sessao vale 30 minutos e o Phill renova sozinho.
var
  Log: TStringList;
  Conta: Integer;
  Empresa, URL: String;
begin
  Log:=TStringList.Create;
  try
    try
      Conta:=SoNumeros(Req.ContentFields.Field('CON_CODIGO').AsString);
      Empresa:=San(Req.ContentFields.Field('empresa').AsString);
      if Conta=0 then raise Exception.Create('Informe a conta.');

      FormMain.Logar(PrefixLog+'(autorizar) conta '+Conta.ToString);
      URL:=IniciarAutorizacaoAilos(DM,Empresa,Conta,URL_SITE+IfThen(EndsText('/',URL_SITE),'','/')+'api/ailos/callback',Log); //o proxy do site manda o /api para o Phill.

      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',URL);
      Result.AddPair('LOG',Log.Text);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(autorizar) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Log.Free;
  end;
end;

//###### AUXILIARES #######

function DadosConta(DM: TDMFirenet; Conta: Integer; const Empresa: String): TJSONObject;
//codigo, nome e banco da conta (sem as credenciais), se a API do banco ja esta disponivel no Angus e como e a consulta de pagamentos
//(LIQUIDACAO: PERIODO no Inter, MARCADOS nos outros). PDF=N no BB e na Ailos, que nao geram o PDF pela API.
//Ailos: CANCELAR=N (nao tem baixa pela API), AUTORIZACAO=S (precisa do login do cooperado) e AUTORIZADOATE (hh:nn da sessao, ou vazio).
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select CON_CODIGO, CON_NOME, CON_BANCO, BAN_NOME from CONTAS left join BANCOS on CON_BANCO=BAN_CODIGO where CON_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Conta;
  DM.Query1.Open;
  Result:=TJSONObject.Create;
  if not DM.Query1.IsEmpty then
  begin
    Result.AddPair('CON_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('CON_CODIGO').AsInteger));
    Result.AddPair('CON_NOME',DM.Query1.FieldByName('CON_NOME').AsString);
    Result.AddPair('CON_BANCO',TJSONNumber.Create(DM.Query1.FieldByName('CON_BANCO').AsInteger));
    Result.AddPair('BAN_NOME',DM.Query1.FieldByName('BAN_NOME').AsString);
    Result.AddPair('API',IfThen((DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_INTER) or (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_SICOOB) or
                                (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_SICREDI) or (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_BB) or
                                (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_AILOS) or (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_SANTANDER) or
                                (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_ITAU) or (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_BRADESCO) or
                                (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_C6),'S','N'));
    //PDF pela API: so Inter, Sicredi e Sicoob.
    Result.AddPair('PDF',IfThen((DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_INTER) or (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_SICREDI) or
                                (DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_SICOOB),'S','N'));
    Result.AddPair('CANCELAR',IfThen(DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_AILOS,'N','S'));
    Result.AddPair('AUTORIZACAO',IfThen(DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_AILOS,'S','N'));
    if DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_AILOS then
    Result.AddPair('AUTORIZADOATE',SessaoAilos(Empresa,Conta));
    Result.AddPair('LIQUIDACAO',IfThen(DM.Query1.FieldByName('CON_BANCO').AsInteger=BANCO_INTER,'PERIODO','MARCADOS'));
  end;
  DM.Query1.Close;
end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
