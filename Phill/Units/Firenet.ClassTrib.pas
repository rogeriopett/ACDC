//Atualizacoes:
//2026.11.30 - Criada para o ClassTribLoc do Angus (cadastro de regras fiscais): listar e localizar as classificacoes tributarias (CLASSTRIB).
//2026.11.30 - Cadastro do FormClassTrib do Firenet: visualizar, inserir, atualizar e excluir (TBClassTrib).
//2026.11.30 - Op atualizarrf (AtualizarRF): "Atualizar ClassTrib com a RF" do FormClassTrib (ACBr + certificado da empresa), numa transacao so.
//2026.11.30 - AtualizarRF usa o certificado guardado na base da empresa (Certificados.CarregarCertificadoEmpresa), no lugar do PAR_ARQUIVOCERTIFICADO.
unit Firenet.ClassTrib;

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
function AtualizarRF(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; Usuario: TJSONObject);
procedure AbrirClassTrib(DM: TDMFirenet; const Codigo: String);
function Erro(const Msg: String): TJSONObject;
function StringISOToDate(const AValor: string): TDateTime;
function RemoveCE(Str: String): String;
function RemoveAcentos(Str:String): String;

const
  PrefixLog='FIRENET.CLASSTRIB: ';
  Campos='CLT_CODIGO, CLT_DESCRICAO, CLT_TRIBUTACAOREGULAR, CLT_REDBASE, CLT_ALIQIBSRED, CLT_ALIQCBSRED, CLT_CREDITOPRESUMIDO, '+
         'CLT_MONOFASICO, CLT_MONODIFERIMENTO, CLT_MONORETENCAO, CLT_MONORETIDO, CLT_TIPOALIQUOTA, CLT_DTATUALIZACAO, CLT_USUARIO';
  //campos S/N da tela (FormClassTrib). O AfterInsert do Firenet grava 'N' em todos.
  CamposSN: array[0..22] of String = ('CLT_REDBASE','CLT_CREDITOPRESUMIDO','CLT_TRIBUTACAOREGULAR','CLT_ESTORNOCREDITO',
    'CLT_MONOFASICO','CLT_MONORETENCAO','CLT_MONORETIDO','CLT_MONODIFERIMENTO',
    'CLT_DOCBPE','CLT_DOCBPETA','CLT_DOCBPETM','CLT_DOCCTE','CLT_DOCCTEOS','CLT_DOCDERE','CLT_DOCNF3E','CLT_DOCNFAG',
    'CLT_DOCNFCE','CLT_DOCNFCOM','CLT_DOCNFE','CLT_DOCNFEABI','CLT_DOCNFGAS','CLT_DOCNFSE','CLT_DOCNFSEVIA');

implementation
uses Acessos, Funcoes, Data.DB, FireDAC.Comp.Client, System.RegularExpressions, ACBrBase, ACBrDFe, ACBrNFe, ACBrDFeSSL, Certificados;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/classtrib', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar (ClassTribLoc).
  RegistrarFuncao('firenet/classtrib','visualizar','ClassificaÁıes Tribut·rias','Visualizar');
  RegistrarFuncao('firenet/classtrib','atualizar', 'ClassificaÁıes Tribut·rias','Editar');
  RegistrarFuncao('firenet/classtrib','inserir',   'ClassificaÁıes Tribut·rias','Incluir');
  RegistrarFuncao('firenet/classtrib','excluir',   'ClassificaÁıes Tribut·rias','Excluir');
  RegistrarFuncao('firenet/classtrib','atualizarrf','ClassificaÁıes Tribut·rias','Atualizar com a Receita Federal');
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
        raise Exception.Create('Empresa n„o informada.');
      end;

      DM.SetarBancoEmpresa(Empresa);

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
      if Operacao='atualizarrf' then Res.Send( AtualizarRF(DM,Req) ).Status(200) else
      begin
        FormMain.Logar(PrefixLog+'sem op.');
        raise Exception.Create('Recurso n„o encontrado.');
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
  Pagina, Registros, Skip: Integer;
  Where, CLT_CODIGO, CLT_DESCRICAO: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    CLT_CODIGO   :=San(Req.ContentFields.Field('CLT_CODIGO').AsString);
    CLT_DESCRICAO:=San(Req.ContentFields.Field('CLT_DESCRICAO').AsString);
    Where:='';
    if CLT_CODIGO<>''    then Where:=Where+' and CLT_CODIGO like '+QuotedStr(CLT_CODIGO+'%');
    if CLT_DESCRICAO<>'' then Where:=Where+' and CLT_DESCRICAO containing '+QuotedStr(CLT_DESCRICAO);

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+CLT_CODIGO+', DESCRICAO: '+CLT_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from CLASSTRIB where 1=1 '+Where+' order by CLT_CODIGO');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  CLT_CODIGO: String;
begin
  try
    CLT_CODIGO:=San(Req.ContentFields.Field('CLT_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+CLT_CODIGO);

    AbrirClassTrib(DM,CLT_CODIGO);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBClassTrib.ToJSONObject);
    DM.TBClassTrib.Close;

    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  CLT_CODIGO: String;
begin
  Usuario:=nil;
  try
    CLT_CODIGO:=San(Req.ContentFields.Field('CLT_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+CLT_CODIGO);

    AbrirClassTrib(DM,CLT_CODIGO);

    DM.TBClassTrib.Edit;
    GravarCampos(DM,Req,Usuario);
    DM.TBClassTrib.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBClassTrib.ToJSONObject);
    DM.TBClassTrib.Close;

    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  CLT_CODIGO: String;
  i: Integer;
begin
  Usuario:=nil;
  try
    //o codigo e digitado (a classificacao da Receita Federal); nao tem generator.
    CLT_CODIGO:=San(Req.ContentFields.Field('CLT_CODIGO').AsString);
    Obrigatorio(CLT_CODIGO,'CÛdigo');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) '+CLT_CODIGO);

    DM.TBClassTrib.Close;
    DM.TBClassTrib.ParamByName('codigo').AsString:=CLT_CODIGO;
    DM.TBClassTrib.Open;
    if not DM.TBClassTrib.IsEmpty then
    raise Exception.Create('J· existe uma classificaÁ„o tribut·ria com o cÛdigo '+CLT_CODIGO+'.');

    DM.TBClassTrib.Insert;
    //igual ao AfterInsert da TBClassTrib do Firenet.
    DM.TBClassTribCLT_CODIGO.Value:=CLT_CODIGO;
    DM.TBClassTribCLT_ALIQCBSRED.Value:=0;
    DM.TBClassTribCLT_ALIQIBSRED.Value:=0;
    for i:=Low(CamposSN) to High(CamposSN) do
    DM.TBClassTrib.FieldByName(CamposSN[i]).AsString:='N';
    DM.TBClassTribCLT_DTCADASTRO.Value:=Date;
    DM.TBClassTribCLT_HRCADASTRO.Value:=Time;
    GravarCampos(DM,Req,Usuario);
    DM.TBClassTrib.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBClassTrib.ToJSONObject);
    DM.TBClassTrib.Close;

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  CLT_CODIGO: String;
  Retorno: TJSONObject;
begin
  try
    CLT_CODIGO:=San(Req.ContentFields.Field('CLT_CODIGO').AsString);
    if CLT_CODIGO='' then
    raise Exception.Create('CÛdigo n„o informado');

    FormMain.Logar(PrefixLog+'(excluir) '+CLT_CODIGO);

    AbrirClassTrib(DM,CLT_CODIGO);
    DM.TBClassTrib.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  CLT_CODIGO: String;
  Retorno: TJSONObject;
begin
  try
    CLT_CODIGO:=San(Req.ContentFields.Field('CLT_CODIGO').AsString);
    if CLT_CODIGO='' then
    raise Exception.Create('CÛdigo n„o informado');

    FormMain.Logar(PrefixLog+'(localizar) '+CLT_CODIGO);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select '+Campos+' from CLASSTRIB where CLT_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsString:=CLT_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('ClassificaÁ„o Tribut·ria n„o encontrada.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function AtualizarRF(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//igual ao CarregarClassTrib do FormClassTrib do Firenet: baixa as classificacoes tributarias da API da SVRS
//(ACBr + certificado digital da empresa, guardado na tabela CERTIFICADOS pelo Angus) e recarrega a CLASSTRIB.
//Diferencas: tudo numa transacao (TRClassTrib), entao um erro no meio deixa a tabela como estava; e o JSON e liberado.
const
  URL='https://cff.svrs.rs.gov.br/api/v1/consultas/classTrib';
var
  NFe: TACBrNFe;
  Valor: TJSONValue;
  RetornoJSON, ListacClassTrib: TJSONArray;
  RetornoSTR, Apelido: String;
  D, I, Qtde: Integer;
  Data: TDateTime;
  Usuario, Retorno: TJSONObject;
  QYApagar: TFDQuery;
begin
  Usuario:=nil;
  NFe:=nil;
  Valor:=nil;
  QYApagar:=nil;
  try
    try
      Usuario:=GetUserFromToken(Req);
      Apelido:=Usuario.GetValue<String>('USU_APELIDO');

      FormMain.Logar(PrefixLog+'(atualizarrf)');

      NFe:=TACBrNFe.Create(nil);
      CarregarCertificadoEmpresa(DM,NFe); //certificado guardado na base da empresa (tela Certificado Digital do Angus).

      RetornoSTR:=NFe.SSL.HTTPGet(URL);
      if RetornoSTR='' then
      raise Exception.Create('A consulta das classificaÁıes tribut·rias n„o retornou dados.');

      Valor:=TJSONObject.ParseJSONValue(TEncoding.UTF8.GetBytes(RetornoSTR),0);
      if not (Valor is TJSONArray) then
      raise Exception.Create('Retorno inv·lido da consulta das classificaÁıes tribut·rias.');
      RetornoJSON:=TJSONArray(Valor);
      if RetornoJSON.Count=0 then
      raise Exception.Create('A consulta n„o retornou nenhum CST.');

      Qtde:=0;
      DM.TRClassTrib.StartTransaction;
      try
        //elimina dados atuais (na mesma transacao da carga).
        QYApagar:=TFDQuery.Create(nil);
        QYApagar.Connection:=DM.FDConnection1;
        QYApagar.Transaction:=DM.TRClassTrib;
        QYApagar.SQL.Text:='delete from CLASSTRIB';
        QYApagar.ExecSQL;

        DM.TBClassTrib.Close;
        DM.TBClassTrib.ParamByName('codigo').AsString:='';
        DM.TBClassTrib.Open;
        for D:=1 to RetornoJSON.Count do
        begin
          ListacClassTrib:=RetornoJSON.Items[D-1].GetValue<TJSONArray>('classificacoesTributarias',nil);
          if ListacClassTrib<>nil then
          begin
            for I:=1 to ListacClassTrib.Count do
            begin
              DM.TBClassTrib.Insert;
              DM.TBClassTribCLT_ALIQCBSRED.Value       :=ListacClassTrib.Items[I-1].GetValue<real>('pRedCBS',0);
              DM.TBClassTribCLT_ALIQIBSRED.Value       :=ListacClassTrib.Items[I-1].GetValue<real>('pRedIBS',0);
              DM.TBClassTribCLT_CODIGO.Value           :=ListacClassTrib.Items[I-1].GetValue<string>('cClassTrib','');
              DM.TBClassTribCLT_CREDITOPRESUMIDO.Value :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFCe',false)=True, 'S', 'N');
              DM.TBClassTribCLT_DESCRICAO.Value        :=UpperCase(RemoveCE(RemoveAcentos(TEncoding.UTF8.GetString(TEncoding.ANSI.GetBytes(ListacClassTrib.Items[I-1].GetValue<string>('DescricaoClassTrib',''))))));
              DM.TBClassTribCLT_DOCBPE.Value           :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndBPe',false)   =True, 'S', 'N');
              DM.TBClassTribCLT_DOCBPETA.Value         :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndBPeTA',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DOCBPETM.Value         :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndBPeTM',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DOCCTE.Value           :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndCTe',false)   =True, 'S', 'N');
              DM.TBClassTribCLT_DOCCTEOS.Value         :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndCTeOS',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DOCDERE.Value          :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndDERE',false)  =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFAG.Value          :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFAg',false)  =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFCE.Value          :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFCe',false)  =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFCOM.Value         :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFCom',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFE.Value           :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFe',false)   =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFEABI.Value        :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFABI',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFGAS.Value         :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFGas',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFSE.Value          :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFSE',false)  =True, 'S', 'N');
              DM.TBClassTribCLT_DOCNFSEVIA.Value       :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNFSVIA',false)=True, 'S', 'N');
              DM.TBClassTribCLT_DOCNF3E.Value          :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndNF3e',false)  =True, 'S', 'N');
              DM.TBClassTribCLT_DOCDIR.Value           :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndDIR',false)   =True, 'S', 'N');
              DM.TBClassTribCLT_DOCDUIMP.Value         :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndDUIMP',false) =True, 'S', 'N');
              DM.TBClassTribCLT_DTATUALIZACAO.Value    :=Date;
              DM.TBClassTribCLT_DTCADASTRO.Value       :=Date;
              DM.TBClassTribCLT_DTPUBLICACAO.Value     :=StringISOToDate(ListacClassTrib.Items[I-1].GetValue<String>('Publicacao',''));

              Data:=StringISOToDate(ListacClassTrib.Items[I-1].GetValue<String>('FimVigencia',''));
              if Data>0 then
              DM.TBClassTribCLT_DTVIGENCIAFIM.Value    :=Data else
              DM.TBClassTribCLT_DTVIGENCIAFIM.Clear;

              DM.TBClassTribCLT_DTVIGENCIAINICIO.Value :=StringISOToDate(ListacClassTrib.Items[I-1].GetValue<String>('InicioVigencia',''));
              DM.TBClassTribCLT_ESTORNOCREDITO.Value   :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndEstornoCred',false)=True, 'S', 'N');
              DM.TBClassTribCLT_HRATUALIZACAO.Value    :=Time;
              DM.TBClassTribCLT_HRCADASTRO.Value       :=Time;
              DM.TBClassTribCLT_LINK.Value             :=RemoveCE(ListacClassTrib.Items[I-1].GetValue<String>('Link',''));
              DM.TBClassTribCLT_MONODIFERIMENTO.Value  :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('MonofasiaDiferimento',false)    =True, 'S', 'N');
              DM.TBClassTribCLT_MONOFASICO.Value       :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('MonofasiaPadrao',false)         =True, 'S', 'N');
              DM.TBClassTribCLT_MONORETENCAO.Value     :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('MonofasiaSujeitaRetencao',false)=True, 'S', 'N');
              DM.TBClassTribCLT_MONORETIDO.Value       :=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('MonofasiaRetidaAnt',false)      =True, 'S', 'N');
              DM.TBClassTribCLT_REDBASE.Value          :=ift(RetornoJSON.Items[D-1].GetValue<Boolean>('IndRedBC',false)=True, 'S', 'N');
              DM.TBClassTribCLT_TIPOALIQUOTA.Value     :=UpperCase(RemoveAcentos(TEncoding.UTF8.GetString(TEncoding.ANSI.GetBytes(ListacClassTrib.Items[I-1].GetValue<String>('TipoAliquota','')))));
              DM.TBClassTribCLT_TIPORECEITA.Value      :=UpperCase(RemoveAcentos(TEncoding.UTF8.GetString(TEncoding.ANSI.GetBytes(ListacClassTrib.Items[I-1].GetValue<String>('TipoReceitaBrutaSN','')))));
              DM.TBClassTribCLT_TRIBUTACAOREGULAR.Value:=ift(ListacClassTrib.Items[I-1].GetValue<boolean>('IndTribRegular',false)=True, 'S', 'N');
              DM.TBClassTribCLT_USUARIO.Value          :=Apelido;
              DM.TBClassTrib.Post;
              Inc(Qtde);
            end;
          end;
        end;
        DM.TBClassTrib.Close;
        DM.TRClassTrib.Commit;
      except
        if DM.TBClassTrib.State in [dsInsert, dsEdit] then DM.TBClassTrib.Cancel;
        if DM.TRClassTrib.Active then DM.TRClassTrib.Rollback;
        raise;
      end;

      FormMain.Logar(PrefixLog+'(atualizarrf) '+Qtde.ToString+' classificacoes carregadas.');

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg','AtualizaÁ„o OK. '+Qtde.ToString+' classificaÁıes tribut·rias carregadas.');
      Result:=Retorno;
    finally
      FreeAndNil(QYApagar);
      FreeAndNil(Valor);
      FreeAndNil(NFe);
      FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atualizarrf) exception: '+ex.Message);
      Result:=Erro('Erro ao carregar a tabela ClassTrib. '+ex.Message);
    end;
  end;
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; Usuario: TJSONObject);
//campos da tela (FormClassTrib) + o BeforePost da TBClassTrib do Firenet (auditoria). O codigo nao muda na edicao.
var
  CLT_DESCRICAO, Valor: String;
  i: Integer;
begin
  CLT_DESCRICAO:=San(Req.ContentFields.Field('CLT_DESCRICAO').AsString);
  Obrigatorio(CLT_DESCRICAO,'DescriÁ„o');

  DM.TBClassTribCLT_DESCRICAO.Value   :=CLT_DESCRICAO;
  DM.TBClassTribCLT_ALIQCBSRED.Value  :=Req.ContentFields.Field('CLT_ALIQCBSRED').AsExtended;
  DM.TBClassTribCLT_ALIQIBSRED.Value  :=Req.ContentFields.Field('CLT_ALIQIBSRED').AsExtended;
  DM.TBClassTribCLT_TIPOALIQUOTA.Value:=San(Req.ContentFields.Field('CLT_TIPOALIQUOTA').AsString);
  //S/N: so grava S ou N (vazio mantem o valor atual).
  for i:=Low(CamposSN) to High(CamposSN) do
  begin
    Valor:=UpperCase(Trim(Req.ContentFields.Field(CamposSN[i]).AsString));
    if (Valor='S') or (Valor='N') then
    DM.TBClassTrib.FieldByName(CamposSN[i]).AsString:=Valor;
  end;
  DM.TBClassTribCLT_DTATUALIZACAO.Value:=Date;
  DM.TBClassTribCLT_HRATUALIZACAO.Value:=Time;
  DM.TBClassTribCLT_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
end;

procedure AbrirClassTrib(DM: TDMFirenet; const Codigo: String);
begin
  DM.TBClassTrib.Close;
  DM.TBClassTrib.ParamByName('codigo').AsString:=Codigo;
  DM.TBClassTrib.Open;
  if DM.TBClassTrib.IsEmpty then
  raise Exception.Create('Registro n„o encontrado.');
end;

function StringISOToDate(const AValor: string): TDateTime;
//igual a do ClassTrib.pas do Firenet: 'AAAA-MM-DD' (ou com hora, 'AAAA-MM-DDThh:mm:ss') em data; vazio ou invalido = 0.
var S: String;
begin
  Result:=0;
  S:=Trim(AValor);

  if (S='') or SameText(S,'null') then
  Exit;

  // MantÈm apenas a parte da data (AAAA-MM-DD)
  if Pos('T', S) > 0 then
  S:=Copy(S, 1, Pos('T', S) - 1);

  try
    Result:=EncodeDate(
      StrToInt(Copy(S, 1, 4)),
      StrToInt(Copy(S, 6, 2)),
      StrToInt(Copy(S, 9, 2))
    );
  except
    Result:=0;
  end;
end;

function RemoveCE(Str: String): String;
//copiada do Funcoes1 do Firenet (usada no AtualizarRF, como no CarregarClassTrib).
var I: Integer;
begin
//  Result:='';
//  for I:=1 to Length(Str) do
//  begin
//    if Ord(Str[I]) in [32..127] then // Verifica se o cÛdigo decimal est· entre 32 e 127
//      Result:=Result+Str[I];
//  end;
  Result:=TRegEx.Replace(Str, '[^a-zA-Z¿-÷ÿ-ˆ¯-ˇ0-9\ \!\#\$\%\&\*\(\)\-\_\=\+\|\<\>\;\:\[\]\{\}\/\\]', '', [roIgnoreCase, roMultiLine]);
end;

function RemoveAcentos(Str:String): String;
//copiada do Funcoes1 do Firenet (usada no AtualizarRF, como no CarregarClassTrib).
const ComAcento='`¥''^~"‡·‚„‰ËÈÍÎÏÌÓÔÚÛÙıˆ˘˙˚¸ÁÒ¿¡¬√ƒ»… ÀÃÕŒœ“”‘’÷Ÿ⁄€‹«—∫™ß¶êÄ∆µ∑•è&';
      SemAcento='      aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN    ECAAANAE';
var X : Integer;
begin {Remove caracteres acentuados de uma string}
  for X:=1 to Length(Str) do
  begin
    if Pos(Str[X],ComAcento)<>0 then
    Str[X]:=SemAcento[Pos(Str[X],ComAcento)];
  end;
  Result:=Str;
end;

function Erro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
