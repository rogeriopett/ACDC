//Atualizacoes:
//2026.11.29 - Relatorios do RecibosRel do Firenet (rel01, RecibosFast), em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Recibos;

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
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;

const
  PrefixLog='FIRENET.RECIBOS: ';
  Campos='RCB_CNOME, RCB_CODIGO, RCB_DATA, RCB_DTATUALIZACAO, RCB_PROVENIENTE, RCB_SNOME, RCB_USUARIO, RCB_VALOR';

implementation
uses Acessos, Funcoes, RecibosFast, FireDAC.Comp.Client, frxClass;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/recibos', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/recibos','visualizar','Recibos','Visualizar');
  RegistrarFuncao('firenet/recibos','atualizar', 'Recibos','Editar');
  RegistrarFuncao('firenet/recibos','inserir',   'Recibos','Incluir');
  RegistrarFuncao('firenet/recibos','excluir',   'Recibos','Excluir');
  RegistrarFuncao('firenet/recibos','rel01','Recibos','Relatório de recibos emitidos');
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

      //relatorios: so rel01..rel01 exatos (cada um e uma funcao no controle de acessos).
      NumRel:=StrToIntDef(Copy(Operacao,4,2),0);
      if (NumRel<1) or (NumRel>1) or (Operacao<>Format('rel%.2d',[NumRel])) then NumRel:=0;

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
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
  Pagina, Registros, Skip, RCB_CODIGO: Integer;
  Where, RCB_CNOME, RCB_SNOME: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina      :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    RCB_CODIGO  :=Req.ContentFields.Field('RCB_CODIGO').AsInteger;
    RCB_CNOME   :=San(Req.ContentFields.Field('RCB_CNOME').AsString);
    RCB_SNOME   :=San(Req.ContentFields.Field('RCB_SNOME').AsString);
    Where:='';
    if RCB_CODIGO<>0 then Where:=Where+' and RCB_CODIGO='+RCB_CODIGO.ToString;
    if RCB_CNOME<>'' then Where:=Where+' and RCB_CNOME like '+QuotedStr(RCB_CNOME+'%');
    if RCB_CNOME<>'' then Where:=Where+' and RCB_SNOME like '+QuotedStr(RCB_SNOME+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+RCB_CODIGO.ToString+', CEDENTE: '+RCB_CNOME+', SACADO: '+RCB_SNOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from RECIBOS where 1=1 '+Where+' order by RCB_DATA desc');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  RCB_CODIGO: Integer;
begin
  try
    RCB_CODIGO:=SoNumeros(Req.ContentFields.Field('RCB_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+RCB_CODIGO.ToString);

    DM.TBRecibos.Close;
    DM.TBRecibos.ParamByName('codigo').AsInteger:=RCB_CODIGO;
    DM.TBRecibos.Open;
    if DM.TBRecibos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBRecibos.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    DM.TBRecibos.Close;

    Result:=Retorno;

  except on ex:Exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro, Usuario: TJSONObject;
  Listagem: TJSONArray;
  RCB_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    RCB_CODIGO:=Req.ContentFields.Field('RCB_CODIGO').AsInteger;

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+RCB_CODIGO.ToString);

    DM.TBRecibos.Close;
    DM.TBRecibos.ParamByName('codigo').AsInteger:=RCB_CODIGO;
    DM.TBRecibos.Open;
    if DM.TBRecibos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBRecibos.Edit;
    //DM.TBRecibosRCB_CODIGO.Value:=
    DM.TBRecibosRCB_CBAIRRO.Value       :=San(Req.ContentFields.Field('RCB_CBAIRRO').AsString);
    DM.TBRecibosRCB_CCEP.Value          :=San(Req.ContentFields.Field('RCB_CCEP').AsString);
    DM.TBRecibosRCB_CCIDADE.Value       :=San(Req.ContentFields.Field('RCB_CCIDADE').AsString);
    DM.TBRecibosRCB_CCNPJCPF.Value      :=San(Req.ContentFields.Field('RCB_CCNPJCPF').AsString);
    DM.TBRecibosRCB_CENDERECO.Value     :=San(Req.ContentFields.Field('RCB_CENDERECO').AsString);
    DM.TBRecibosRCB_CFONE1.Value        :=San(Req.ContentFields.Field('RCB_CFONE1').AsString);
    DM.TBRecibosRCB_CNOME.Value         :=San(Req.ContentFields.Field('RCB_CNOME').AsString);
    DM.TBRecibosRCB_CNUMERO.Value       :=San(Req.ContentFields.Field('RCB_CNUMERO').AsString);
    DM.TBRecibosRCB_DATA.Value          :=Req.ContentFields.Field('RCB_DATA').AsDate;
    DM.TBRecibosRCB_DTATUALIZACAO.Value :=Date;
    //DM.TBRecibosRCB_DTCADASTRO.Value:=
    DM.TBRecibosRCB_HRATUALIZACAO.Value :=Time;
    //DM.TBRecibosRCB_HRCADASTRO.Value:=
    DM.TBRecibosRCB_PROVENIENTE.Value   :=San(Req.ContentFields.Field('RCB_PROVENIENTE').AsString);
    DM.TBRecibosRCB_SBAIRRO.Value       :=San(Req.ContentFields.Field('RCB_SBAIRRO').AsString);
    DM.TBRecibosRCB_SCEP.Value          :=San(Req.ContentFields.Field('RCB_SCEP').AsString);
    DM.TBRecibosRCB_SCIDADE.Value       :=San(Req.ContentFields.Field('RCB_SCIDADE').AsString);
    DM.TBRecibosRCB_SCNPJCPF.Value      :=San(Req.ContentFields.Field('RCB_SCNPJCPF').AsString);
    DM.TBRecibosRCB_SENDERECO.Value     :=San(Req.ContentFields.Field('RCB_SENDERECO').AsString);
    DM.TBRecibosRCB_SFONE1.Value        :=San(Req.ContentFields.Field('RCB_SFONE1').AsString);
    DM.TBRecibosRCB_SNOME.Value         :=San(Req.ContentFields.Field('RCB_SNOME').AsString);
    DM.TBRecibosRCB_SNUMERO.Value       :=San(Req.ContentFields.Field('RCB_SNUMERO').AsString);
    DM.TBRecibosRCB_USUARIO.Value       :=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBRecibosRCB_VALOR.Value         :=Req.ContentFields.Field('RCB_VALOR').AsExtended;
    DM.TBRecibosRCB_VALOREXTENSO.Value  :=San(Req.ContentFields.Field('RCB_VALOREXTENSO').AsString);
    DM.TBRecibos.Post;

    Registro:=DM.TBRecibos.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    Result:=Retorno;

  except on ex:Exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  RCB_CNOME, RCB_SNOME: String;
  RCB_VALOR: Extended;
begin
  Usuario:=nil;
  try
    RCB_CNOME:=San(Req.ContentFields.Field('RCB_CNOME').AsString);
    RCB_SNOME:=San(Req.ContentFields.Field('RCB_SNOME').AsString);
    RCB_VALOR:=Req.ContentFields.Field('RCB_VALOR').AsExtended;

    Obrigatorio(RCB_CNOME,'Nome Cedente');
    Obrigatorio(RCB_SNOME,'Nome Sacado');
    Obrigatorio(RCB_VALOR.ToString,'Valor');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBRecibos.Open;
    DM.TBRecibos.Insert;
    //DM.TBRecibosRCB_CODIGO.Value:=
    DM.TBRecibosRCB_CBAIRRO.Value       :=San(Req.ContentFields.Field('RCB_CBAIRRO').AsString);
    DM.TBRecibosRCB_CCEP.Value          :=San(Req.ContentFields.Field('RCB_CCEP').AsString);
    DM.TBRecibosRCB_CCIDADE.Value       :=San(Req.ContentFields.Field('RCB_CCIDADE').AsString);
    DM.TBRecibosRCB_CCNPJCPF.Value      :=San(Req.ContentFields.Field('RCB_CCNPJCPF').AsString);
    DM.TBRecibosRCB_CENDERECO.Value     :=San(Req.ContentFields.Field('RCB_CENDERECO').AsString);
    DM.TBRecibosRCB_CFONE1.Value        :=San(Req.ContentFields.Field('RCB_CFONE1').AsString);
    DM.TBRecibosRCB_CNOME.Value         :=San(Req.ContentFields.Field('RCB_CNOME').AsString);
    DM.TBRecibosRCB_CNUMERO.Value       :=San(Req.ContentFields.Field('RCB_CNUMERO').AsString);
    DM.TBRecibosRCB_DATA.Value          :=StrToDate(Req.ContentFields.Field('RCB_DATA').AsString);
    DM.TBRecibosRCB_DTATUALIZACAO.Value :=Date;
    DM.TBRecibosRCB_DTCADASTRO.Value    :=Date;
    DM.TBRecibosRCB_HRATUALIZACAO.Value :=Time;
    DM.TBRecibosRCB_HRCADASTRO.Value    :=Time;
    DM.TBRecibosRCB_PROVENIENTE.Value   :=San(Req.ContentFields.Field('RCB_PROVENIENTE').AsString);
    DM.TBRecibosRCB_SBAIRRO.Value       :=San(Req.ContentFields.Field('RCB_SBAIRRO').AsString);
    DM.TBRecibosRCB_SCEP.Value          :=San(Req.ContentFields.Field('RCB_SCEP').AsString);
    DM.TBRecibosRCB_SCIDADE.Value       :=San(Req.ContentFields.Field('RCB_SCIDADE').AsString);
    DM.TBRecibosRCB_SCNPJCPF.Value      :=San(Req.ContentFields.Field('RCB_SCNPJCPF').AsString);
    DM.TBRecibosRCB_SENDERECO.Value     :=San(Req.ContentFields.Field('RCB_SENDERECO').AsString);
    DM.TBRecibosRCB_SFONE1.Value        :=San(Req.ContentFields.Field('RCB_SFONE1').AsString);
    DM.TBRecibosRCB_SNOME.Value         :=San(Req.ContentFields.Field('RCB_SNOME').AsString);
    DM.TBRecibosRCB_SNUMERO.Value       :=San(Req.ContentFields.Field('RCB_SNUMERO').AsString);
    DM.TBRecibosRCB_USUARIO.Value       :=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBRecibosRCB_VALOR.Value         :=Req.ContentFields.Field('RCB_VALOR').AsExtended;
    DM.TBRecibosRCB_VALOREXTENSO.Value  :=San(Req.ContentFields.Field('RCB_VALOREXTENSO').AsString);
    DM.TBRecibos.Post;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBRecibos.ToJSONObject);

    DM.TBRecibos.Close;

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  RCB_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    RCB_CODIGO:=SoNumeros(Req.ContentFields.Field('RCB_CODIGO').AsString);
    if RCB_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+RCB_CODIGO.ToString);

    DM.TBRecibos.Close;
    DM.TBRecibos.ParamByName('codigo').AsInteger:=RCB_CODIGO;
    DM.TBRecibos.Open;
    if DM.TBRecibos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBRecibos.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  RCB_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    RCB_CODIGO:=Req.ContentFields.Field('RCB_CODIGO').AsInteger;
    if RCB_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+RCB_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select RCB_CODIGO, RCB_SNOME, RCB_CNOME from RECIBOS where RCB_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=RCB_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

//###### RELATORIOS #######
//rel01: o relatorio do RecibosRel do Firenet (Recibos emitidos no periodo = frxReport2/QY02; o SQL esta no RecibosFast.dfm).
//O frxReport1 do RecibosFast e a impressao do recibo, que nao faz parte do RecibosRel.
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
var Retorno, Usuario: TJSONObject;
  FormRecibosFast: TFormRecibosFast;
  QY: TFDQuery;
  Rel: TfrxReport;
  DataInicial, DataFinal: TDate;
  i: Integer;

  procedure V(const Nome, Valor: String);
  begin
    Rel.Variables[Nome]:=QuotedStr(Valor);
  end;

begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormRecibosFast:=nil;
  try
    DataInicial:=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal  :=Req.ContentFields.Field('datafinal').AsDate;

    FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+')');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormRecibosFast:=TFormRecibosFast.Create(nil);
    try
      //conexao da requisicao em todas as queries e transacoes do form (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      for i:=0 to FormRecibosFast.ComponentCount-1 do
        if FormRecibosFast.Components[i] is TFDQuery then TFDQuery(FormRecibosFast.Components[i]).Connection:=DM.FDConnection1 else
        if FormRecibosFast.Components[i] is TFDTransaction then TFDTransaction(FormRecibosFast.Components[i]).Connection:=DM.FDConnection1;

      QY :=FormRecibosFast.QY02;
      Rel:=FormRecibosFast.frxReport2;
      QY.Close;
      QY.ParamByName('datainicial').AsDate:=DataInicial;
      QY.ParamByName('datafinal').AsDate:=DataFinal;
      QY.Open;

      V('TITULO','Recibos por usuário');
      CarregarLogoSVGFast(DM,Rel);
      V('USUARIO',Usuario.GetValue<String>('USU_APELIDO'));
      V('HEADER1',DM.TBEmpresaEMP_NOME.Value);
      V('HEADER2',DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      V('HEADER3',DM.TBEmpresaEMP_CNPJ.Value);
      V('USU_LOGIN','');

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(Rel,FormRecibosFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormRecibosFast);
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

end.
