//Atualizacoes:
//2026.12.07 - Criada: inutilizacao de faixa de numeros de NF-e (FormNfeInutilizadas do Firenet, tabela NFEINUTILIZADAS): cadastro
//             da faixa e a inutilizacao na SEFAZ (InutilizaNroNF2G), com o procInutNFe na pasta das NF-e.
unit Firenet.NfeInutilizadas;

//##############################################################################
// A TBNfeInutilizadas do DM nao tem os eventos do Firenet; as regras deles   //
// ficam aqui:                                                                //
// - AfterInsert: ano atual, modelo 55 e serie 1 quando nao vierem da tela;   //
// - AfterPost: numero final >= inicial, faixa de no maximo 1000 numeros e    //
//   justificativa com no minimo 15 caracteres (no Firenet, conferidos depois //
//   de gravar; aqui, antes);                                                 //
// - AfterEdit/BeforeDelete: faixa protocolada nao e alterada nem excluida.   //
// O XML fica na pasta das NF-e do mes do cadastro da faixa (PastaNfe), com o //
// nome do Firenet: <ano>.<CNPJ>.<modelo>.<serie>.<inicial>-<final>-          //
// procInutNFe.xml.                                                           //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inutilizar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

const
  PrefixLog='FIRENET.NFEINUTILIZADAS: ';
  Campos='NIN_CODIGO, NIN_ANO, NIN_MODELO, NIN_SERIE, NIN_NUMINICIAL, NIN_NUMFINAL, NIN_JUSTIFICATIVA, NIN_PROTOCOLO, NIN_PROTOCOLODH, '+
         'NIN_DTCADASTRO, NIN_DTATUALIZACAO, NIN_USUARIO';
  FaixaMaxima=1000;

implementation
uses System.Classes, System.IOUtils, Data.DB, Acessos, Funcoes, NFe_Util_2G_TLB, NfeComum;

//auxiliares, no fim da unit.
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;
function ApelidoUsuario(Req: THorseRequest): String; forward;
function Digitos(const Texto: String): String; forward;
procedure SalvarArquivo(const FileName, Conteudo: String); forward;
procedure AbrirFaixa(DM: TDMFirenet; NIN_CODIGO: Integer); forward;
procedure LerCampos(DM: TDMFirenet; Req: THorseRequest); forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/nfeinutilizadas', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livre: listar.
  RegistrarFuncao('firenet/nfeinutilizadas','visualizar','NF-e - Inutilização de Faixa','Visualizar');
  RegistrarFuncao('firenet/nfeinutilizadas','inserir',   'NF-e - Inutilização de Faixa','Incluir');
  RegistrarFuncao('firenet/nfeinutilizadas','atualizar', 'NF-e - Inutilização de Faixa','Editar');
  RegistrarFuncao('firenet/nfeinutilizadas','excluir',   'NF-e - Inutilização de Faixa','Excluir');
  RegistrarFuncao('firenet/nfeinutilizadas','inutilizar','NF-e - Inutilização de Faixa','Inutilizar na SEFAZ');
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

      if Operacao='listar'     then Res.Send( Listar(DM,Req)             ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req)         ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)            ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)          ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)            ).Status(200) else
      if Operacao='inutilizar' then Res.Send( Inutilizar(DM,Req,Empresa) ).Status(200) else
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

//###### OPERACOES #######

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op listar: pagina e os filtros do FormNfeInutilizadasLoc: NIN_CODIGO, NUMERO (dentro da faixa), NIN_JUSTIFICATIVA, NIN_PROTOCOLO e
//datainicial/datafinal (NIN_DTCADASTRO, aaaa-mm-dd; so com as duas). As mais novas primeiro.
var
  Pagina, Registros, Skip, NIN_CODIGO, NUMERO: Integer;
  Where, Justificativa, Protocolo, DataInicial, DataFinal: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    NIN_CODIGO   :=SoNumeros(Req.ContentFields.Field('NIN_CODIGO').AsString);
    NUMERO       :=SoNumeros(Req.ContentFields.Field('NUMERO').AsString);
    Justificativa:=San(Req.ContentFields.Field('NIN_JUSTIFICATIVA').AsString);
    Protocolo    :=San(Req.ContentFields.Field('NIN_PROTOCOLO').AsString,4);
    DataInicial  :=Trim(Req.ContentFields.Field('datainicial').AsString);
    DataFinal    :=Trim(Req.ContentFields.Field('datafinal').AsString);
    if Pagina<1 then Pagina:=1;

    Where:='';
    if NIN_CODIGO<>0       then Where:=Where+' and NIN_CODIGO=:codigo';
    if NUMERO<>0           then Where:=Where+' and :numero between NIN_NUMINICIAL and NIN_NUMFINAL';
    if Justificativa<>''   then Where:=Where+' and NIN_JUSTIFICATIVA like :justificativa';
    if Protocolo<>''       then Where:=Where+' and NIN_PROTOCOLO like :protocolo';
    if (DataInicial<>'') and (DataFinal<>'') then Where:=Where+' and NIN_DTCADASTRO between :datainicial and :datafinal';

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from NFEINUTILIZADAS where 1=1'+Where+
                        ' order by NIN_CODIGO desc';
    if NIN_CODIGO<>0     then DM.Query1.ParamByName('codigo').AsInteger:=NIN_CODIGO;
    if NUMERO<>0         then DM.Query1.ParamByName('numero').AsInteger:=NUMERO;
    if Justificativa<>'' then DM.Query1.ParamByName('justificativa').AsString:=Justificativa+'%';
    if Protocolo<>''     then DM.Query1.ParamByName('protocolo').AsString:=Protocolo+'%';
    if (DataInicial<>'') and (DataFinal<>'') then
    begin
      DM.Query1.ParamByName('datainicial').AsDate:=Req.ContentFields.Field('datainicial').AsDate;
      DM.Query1.ParamByName('datafinal').AsDate:=Req.ContentFields.Field('datafinal').AsDate;
    end;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(listar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op visualizar: NIN_CODIGO.
begin
  try
    AbrirFaixa(DM,SoNumeros(Req.ContentFields.Field('NIN_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(visualizar) '+DM.TBNfeInutilizadasNIN_CODIGO.AsString);
    Result:=RetornoOK(DM.TBNfeInutilizadas.ToJSONObject);

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op inserir: NIN_ANO, NIN_MODELO, NIN_SERIE, NIN_NUMINICIAL, NIN_NUMFINAL e NIN_JUSTIFICATIVA. AfterInsert/AfterPost do Firenet.
var Apelido: String;
begin
  try
    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'(inserir) por '+Apelido);

    DM.TBNfeInutilizadas.Close;
    DM.TBNfeInutilizadas.ParamByName('codigo').AsInteger:=-1;
    DM.TBNfeInutilizadas.Open;
    DM.TBNfeInutilizadas.Insert;
    //AfterInsert da TBNfeInutilizadas do Firenet.
    DM.TBNfeInutilizadasNIN_ANO.Value:=FormatDateTime('yyyy',Date);
    DM.TBNfeInutilizadasNIN_MODELO.Value:=55;
    DM.TBNfeInutilizadasNIN_SERIE.Value:=1;
    DM.TBNfeInutilizadasNIN_PROTOCOLO.Value:='';
    DM.TBNfeInutilizadasNIN_PROTOCOLODH.Value:='';
    DM.TBNfeInutilizadasNIN_DTCADASTRO.Value:=Date;
    DM.TBNfeInutilizadasNIN_HRCADASTRO.Value:=Time;
    LerCampos(DM,Req);
    DM.TBNfeInutilizadasNIN_DTATUALIZACAO.Value:=Date;
    DM.TBNfeInutilizadasNIN_HRATUALIZACAO.Value:=Time;
    DM.TBNfeInutilizadasNIN_USUARIO.Value:=Apelido;
    DM.TBNfeInutilizadas.Post;

    Result:=RetornoOK(DM.TBNfeInutilizadas.ToJSONObject);

  except on ex:Exception do
    begin
      if DM.TBNfeInutilizadas.State in [dsEdit,dsInsert] then DM.TBNfeInutilizadas.Cancel;
      FormMain.Logar(PrefixLog+'(inserir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op atualizar: NIN_CODIGO e os campos do inserir. So a faixa ainda nao protocolada (AfterEdit do Firenet).
var Apelido: String;
begin
  try
    Apelido:=ApelidoUsuario(Req);
    AbrirFaixa(DM,SoNumeros(Req.ContentFields.Field('NIN_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(atualizar) '+DM.TBNfeInutilizadasNIN_CODIGO.AsString+' por '+Apelido);
    if Trim(DM.TBNfeInutilizadasNIN_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Não é possível alterar uma inutilização já protocolada.');

    DM.TBNfeInutilizadas.Edit;
    LerCampos(DM,Req);
    DM.TBNfeInutilizadasNIN_DTATUALIZACAO.Value:=Date;
    DM.TBNfeInutilizadasNIN_HRATUALIZACAO.Value:=Time;
    DM.TBNfeInutilizadasNIN_USUARIO.Value:=Apelido;
    DM.TBNfeInutilizadas.Post;

    Result:=RetornoOK(DM.TBNfeInutilizadas.ToJSONObject);

  except on ex:Exception do
    begin
      if DM.TBNfeInutilizadas.State in [dsEdit,dsInsert] then DM.TBNfeInutilizadas.Cancel;
      FormMain.Logar(PrefixLog+'(atualizar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op excluir: NIN_CODIGO. So a faixa ainda nao protocolada (BeforeDelete/AfterDelete do Firenet).
begin
  try
    AbrirFaixa(DM,SoNumeros(Req.ContentFields.Field('NIN_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(excluir) '+DM.TBNfeInutilizadasNIN_CODIGO.AsString+' por '+ApelidoUsuario(Req));
    if Trim(DM.TBNfeInutilizadasNIN_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Não é possível eliminar uma inutilização já protocolada.');
    DM.TBNfeInutilizadas.Delete;
    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(excluir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Inutilizar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op inutilizar: NIN_CODIGO. InutilizarNFe1Click do FormNfeInutilizadas: inutiliza a faixa na SEFAZ (InutilizaNroNF2G) e, com o
//protocolo, grava o protocolo, a data/hora e o procInutNFe. Devolve {MOTIVO, PROTOCOLO, PROTOCOLODH, REGISTRO}.
var
  U: NFe_Util_2G_Interface;
  ProcInut, Protocolo, ProtocoloDH, MsgDados, MsgResultado, MsgRetWS: WideString;
  cStat: Integer;
  Apelido, Pasta, NomeArquivo, Certificado, CNPJ: String;
  Retorno: TJSONObject;
begin
  try
    Apelido:=ApelidoUsuario(Req);
    AbrirFaixa(DM,SoNumeros(Req.ContentFields.Field('NIN_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(inutilizar) '+DM.TBNfeInutilizadasNIN_CODIGO.AsString+' por '+Apelido);
    if Trim(DM.TBNfeInutilizadasNIN_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Inutilização já protocolada.');

    DM.AbrirEmpresaParametros;
    CNPJ:=Digitos(DM.TBEmpresaEMP_CNPJ.Value);
    Pasta:=PastaNfe(Empresa,DM.TBNfeInutilizadasNIN_DTCADASTRO.Value);
    if not ForceDirectories(Pasta) then
    raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFe no servidor.');
    Certificado:=NomeCertificadoFlexDocs(DM);

    MsgDados:='';
    MsgRetWS:='';
    MsgResultado:='';
    Protocolo:='';
    ProtocoloDH:='';
    cStat:=0;
    IniciarCOM;
    try
      U:=CoUtil.Create;
      try
        ProcInut:=U.InutilizaNroNF2G(DM.TBParametrosPAR_SIGLAWS.Value,
                                     StrToInt(DM.TBParametrosPAR_TIPOAMBIENTE.Value),
                                     Certificado,
                                     DM.TBParametrosPAR_VERSAOXML.Value,
                                     MsgDados,
                                     MsgRetWS,
                                     cStat,
                                     MsgResultado,
                                     IntToStr(DM.TBEmpresaEMP_ESTADOCODIGO.Value),
                                     Copy(DM.TBNfeInutilizadasNIN_ANO.Value,3,2),
                                     CNPJ,
                                     IntToStr(DM.TBNfeInutilizadasNIN_MODELO.Value),
                                     IntToStr(DM.TBNfeInutilizadasNIN_SERIE.Value),
                                     IntToStr(DM.TBNfeInutilizadasNIN_NUMINICIAL.Value),
                                     IntToStr(DM.TBNfeInutilizadasNIN_NUMFINAL.Value),
                                     Trim(DM.TBNfeInutilizadasNIN_JUSTIFICATIVA.Value), //"animais, colocam espaco no final" (Firenet).
                                     Protocolo,
                                     ProtocoloDH,
                                     ProxyNFe(DM),
                                     DM.TBParametrosPAR_PROXYUSER.Value,
                                     DM.TBParametrosPAR_PROXYPASSWORD.Value,
                                     DM.TBParametrosPAR_LICENCADLL.Value);
      finally
        U:=nil;
      end;
    finally
      FinalizarCOM;
    end;
    FormMain.Logar(PrefixLog+'(inutilizar) '+DM.TBNfeInutilizadasNIN_CODIGO.AsString+' retorno '+cStat.ToString+' - '+String(MsgResultado));
    if Protocolo='' then
    raise Exception.Create('A inutilização não foi registrada pela SEFAZ.'+#13#10#13#10+String(MsgResultado));

    DM.TBNfeInutilizadas.Edit;
    DM.TBNfeInutilizadasNIN_PROTOCOLO.Value:=Protocolo;
    DM.TBNfeInutilizadasNIN_PROTOCOLODH.Value:=ProtocoloDH;
    DM.TBNfeInutilizadasNIN_DTATUALIZACAO.Value:=Date;
    DM.TBNfeInutilizadasNIN_HRATUALIZACAO.Value:=Time;
    DM.TBNfeInutilizadasNIN_USUARIO.Value:=Apelido;
    DM.TBNfeInutilizadas.Post;

    NomeArquivo:=DM.TBNfeInutilizadasNIN_ANO.Value+'.'+CNPJ+'.'+
                 IntToStr(DM.TBNfeInutilizadasNIN_MODELO.Value)+'.'+
                 Format('%.3d',[DM.TBNfeInutilizadasNIN_SERIE.Value])+'.'+
                 Format('%.9d',[DM.TBNfeInutilizadasNIN_NUMINICIAL.Value])+'-'+
                 Format('%.9d',[DM.TBNfeInutilizadasNIN_NUMFINAL.Value])+'-procInutNFe.xml';
    if ProcInut<>'' then
    SalvarArquivo(Pasta+NomeArquivo,ProcInut) else
    SalvarArquivo(Pasta+NomeArquivo,MsgRetWS);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('MOTIVO',String(MsgResultado));
    Retorno.AddPair('PROTOCOLO',String(Protocolo));
    Retorno.AddPair('PROTOCOLODH',String(ProtocoloDH));
    Retorno.AddPair('REGISTRO',DM.TBNfeInutilizadas.ToJSONObject);
    Result:=RetornoOK(Retorno);

  except on ex:Exception do
    begin
      if DM.TBNfeInutilizadas.State in [dsEdit,dsInsert] then DM.TBNfeInutilizadas.Cancel;
      FormMain.Logar(PrefixLog+'(inutilizar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### AUXILIARES #######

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

function Digitos(const Texto: String): String;
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(Texto) do
    if CharInSet(Texto[i],['0'..'9']) then Result:=Result+Texto[i];
end;

procedure SalvarArquivo(const FileName, Conteudo: String);
//UTF-8 sem BOM (o AnsiToUtf8 do Firenet).
begin
  TFile.WriteAllBytes(FileName,TEncoding.UTF8.GetBytes(Conteudo));
end;

procedure AbrirFaixa(DM: TDMFirenet; NIN_CODIGO: Integer);
begin
  if NIN_CODIGO=0 then
  raise Exception.Create('Código não informado.');
  DM.TBNfeInutilizadas.Close;
  DM.TBNfeInutilizadas.ParamByName('codigo').AsInteger:=NIN_CODIGO;
  DM.TBNfeInutilizadas.Open;
  if DM.TBNfeInutilizadas.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

procedure LerCampos(DM: TDMFirenet; Req: THorseRequest);
//campos da tela, com as conferencias do AfterPost da TBNfeInutilizadas do Firenet (aqui antes de gravar). A tabela precisa estar em
//Insert ou Edit; campo vazio mantem o valor atual (no inserir, os padroes do AfterInsert).
var
  Ano, Justificativa: String;
  Modelo, Serie, Inicial, Final: Integer;
begin
  Ano:=Trim(Req.ContentFields.Field('NIN_ANO').AsString);
  if Ano<>'' then DM.TBNfeInutilizadasNIN_ANO.Value:=Ano;
  if Trim(Req.ContentFields.Field('NIN_MODELO').AsString)<>'' then
  DM.TBNfeInutilizadasNIN_MODELO.Value:=SoNumeros(Req.ContentFields.Field('NIN_MODELO').AsString);
  if Trim(Req.ContentFields.Field('NIN_SERIE').AsString)<>'' then
  DM.TBNfeInutilizadasNIN_SERIE.Value:=SoNumeros(Req.ContentFields.Field('NIN_SERIE').AsString);
  DM.TBNfeInutilizadasNIN_NUMINICIAL.Value:=SoNumeros(Req.ContentFields.Field('NIN_NUMINICIAL').AsString);
  DM.TBNfeInutilizadasNIN_NUMFINAL.Value:=SoNumeros(Req.ContentFields.Field('NIN_NUMFINAL').AsString);
  Justificativa:=San(Req.ContentFields.Field('NIN_JUSTIFICATIVA').AsString,0);
  Justificativa:=Trim(Copy(Trim(Justificativa.Replace(#13#10,' ').Replace(#13,' ').Replace(#10,' ')),1,120));
  DM.TBNfeInutilizadasNIN_JUSTIFICATIVA.Value:=Justificativa;

  Ano:=DM.TBNfeInutilizadasNIN_ANO.Value;
  Modelo:=DM.TBNfeInutilizadasNIN_MODELO.Value;
  Serie:=DM.TBNfeInutilizadasNIN_SERIE.Value;
  Inicial:=DM.TBNfeInutilizadasNIN_NUMINICIAL.Value;
  Final:=DM.TBNfeInutilizadasNIN_NUMFINAL.Value;
  if (Length(Ano)<>4) or (Digitos(Ano)<>Ano) then raise Exception.Create('Ano inválido: informe o ano com 4 dígitos.');
  if (Modelo<>55) and (Modelo<>65) then raise Exception.Create('Modelo inválido: informe 55 (NF-e) ou 65 (NFC-e).');
  if (Serie<0) or (Serie>999) then raise Exception.Create('Série inválida.');
  if Inicial<=0 then raise Exception.Create('Informe o número inicial.');
  if Final<Inicial then raise Exception.Create('O número final não pode ser menor que o número inicial.');
  if (Final-Inicial)>FaixaMaxima then
  raise Exception.Create('A faixa de inutilização não pode ultrapassar '+IntToStr(FaixaMaxima)+' números. ('+IntToStr(Final-Inicial)+')');
  if Length(Justificativa)<15 then
  raise Exception.Create('A justificativa deve ter no mínimo 15 caracteres. ('+IntToStr(Length(Justificativa))+')');
end;

end.
