//Atualizacoes:
//2026.12.11 - Criada: NFC-e no Angus (rota firenet/nfces), port do FormNfce, FormNfceLoc, FormNfceProtocolo e FormNfceArquivosXML do
//             Firenet (etapa 1: consulta). Listar, visualizar (capa, itens, pagamentos e logs), parametros, informar protocolo, localizar
//             no contas a receber e no estoque, arquivos XML, ZIP dos XMLs, associar XML baixado e ZIP dos XMLs do mes. A NFC-e nasce no
//             caixa (rota firenet/caixa); a emissao (NfceEmissor), a inutilizacao e as contingencias ficam nas proximas etapas.
//2026.12.11 - Op danfce (DANFCE em PDF, NfceImpressao).
unit Firenet.Nfces;

//##############################################################################
// No Firenet o FormNfce e so consulta (incluir/alterar/excluir item dizem    //
// "nao disponivel"): a NFC-e e gravada pelo caixa (FormNfceCaixa).           //
// Diferencas de proposito:                                                   //
// - com codigo ou chave de acesso, o listar ignora o periodo;               //
// - o estoque e procurado por 'NFCE-<codigo>' (o que a baixa grava) e por    //
//   'NFCE-<codigo>/%' (o Firenet so procurava o segundo e nao achava nada),  //
//   como na NF-e do Phill.                                                   //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InformarProtocolo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Movimentos(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
function Arquivos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ArquivoXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ZipNfce(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function AssociarXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

//usadas tambem pelo caixa e pelos emissores.
function RegistroNfce(DM: TDMFirenet): TJSONObject;
function VisualizarNfce(DM: TDMFirenet; NFC_CODIGO: Integer): TJSONObject;
function ApelidoUsuario(Req: THorseRequest): String;
function RetornoOK(Msg: TJSONValue): TJSONObject;
function RetornoErro(const Msg: String): TJSONObject;

const
  PrefixLog='FIRENET.NFCE: ';
  Campos='NFC_CODIGO, NFC_DTEMISSAO, NFC_HRCADASTRO, NFC_CLIENTE, NFC_NOME, NFC_CPF, NFC_CNPJ, NFC_STATUS, NFC_CONTINGENCIA, '+
         'NFC_VALORTOTAL, NFC_PROTOCOLO, NFC_CHAVEACESSO, NFC_VENDA, NFC_VENDEDOR, VEN_NOME';
  TamanhoMaximoXML=5*1024*1024;

implementation
uses Acessos, Funcoes, Data.DB, System.Classes, System.IOUtils, System.Types, System.Zip, System.RegularExpressions,
     FireDAC.Comp.Client, NfceComum, NfceImpressao, ZiparDFE;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/nfces', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e parametros.
  RegistrarFuncao('firenet/nfces','visualizar',  'NFC-e','Visualizar');
  RegistrarFuncao('firenet/nfces','protocolo',   'NFC-e','Informar protocolo de autorização');
  RegistrarFuncao('firenet/nfces','receber',     'NFC-e','Localizar a NFC-e no contas a receber');
  RegistrarFuncao('firenet/nfces','estoque',     'NFC-e','Localizar a NFC-e na movimentação do estoque');
  RegistrarFuncao('firenet/nfces','arquivos',    'NFC-e','Ver os arquivos XML da NFC-e');
  RegistrarFuncao('firenet/nfces','xml',         'NFC-e','Baixar arquivo XML da NFC-e');
  RegistrarFuncao('firenet/nfces','zip',         'NFC-e','Baixar ZIP dos XMLs da NFC-e');
  RegistrarFuncao('firenet/nfces','associarxml', 'NFC-e','Associar arquivo XML baixado');
  RegistrarFuncao('firenet/nfces','danfce',      'NFC-e','Imprimir DANFCE');
  RegistrarFuncao('firenet/nfces','zipperiodo',  'NFC-e','Baixar ZIP dos XMLs do mês (NF-e, NFC-e, NFS-e, CT-e e MDF-e)');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
begin
  DM:=nil;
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

      if Operacao='listar'      then Res.Send( Listar(DM,Req)                   ).Status(200) else
      if Operacao='visualizar'  then Res.Send( Visualizar(DM,Req)               ).Status(200) else
      if Operacao='parametros'  then Res.Send( Parametros(DM,Req)               ).Status(200) else
      if Operacao='protocolo'   then Res.Send( InformarProtocolo(DM,Req)        ).Status(200) else
      if Operacao='receber'     then Res.Send( Movimentos(DM,Req,Operacao)      ).Status(200) else
      if Operacao='estoque'     then Res.Send( Movimentos(DM,Req,Operacao)      ).Status(200) else
      if Operacao='arquivos'    then Res.Send( Arquivos(DM,Req,Empresa)         ).Status(200) else
      if Operacao='xml'         then Res.Send( ArquivoXML(DM,Req,Empresa)       ).Status(200) else
      if Operacao='zip'         then Res.Send( ZipNfce(DM,Req,Empresa)          ).Status(200) else
      if Operacao='associarxml' then Res.Send( AssociarXML(DM,Req,Empresa)      ).Status(200) else
      if Operacao='danfce'      then Res.Send( NfceImpressao.Danfce(DM,Req)     ).Status(200) else
      if Operacao='zipperiodo'  then Res.Send( ZiparDFE.ZipPeriodo(Req,Empresa) ).Status(200) else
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

//###### CONSULTA #######

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//filtros do FormNfceLoc: periodo da emissao, codigo, cliente (codigo ou nome), chave de acesso e status (T = todas), mais a situacao da
//contingencia (NFC_CONTINGENCIA: N, S emitida offline, P pendente de consulta; T = todas). Com codigo ou chave, o periodo nao entra.
var
  Pagina, Registros, Skip, NFC_CLIENTE, NFC_CODIGO: Integer;
  Where, NFC_NOME, NFC_STATUS, NFC_CHAVEACESSO, NFC_CONTINGENCIA: String;
  Retorno: TJSONObject;
  DataInicial, DataFinal: TDate;
  PorPeriodo: Boolean;
begin
  try
    Pagina          :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    NFC_CLIENTE     :=Req.ContentFields.Field('NFC_CLIENTE').AsInteger;
    NFC_CODIGO      :=Req.ContentFields.Field('NFC_CODIGO').AsInteger;
    NFC_NOME        :=Trim(Req.ContentFields.Field('NFC_NOME').AsString);
    NFC_STATUS      :=San(Req.ContentFields.Field('NFC_STATUS').AsString);
    NFC_CONTINGENCIA:=San(Req.ContentFields.Field('NFC_CONTINGENCIA').AsString);
    NFC_CHAVEACESSO :=SoDigitos(Req.ContentFields.Field('NFC_CHAVEACESSO').AsString);
    if Pagina<1 then Pagina:=1;

    PorPeriodo:=(NFC_CODIGO=0) and (NFC_CHAVEACESSO='');
    Where:=' 1=1';
    if PorPeriodo then
    begin
      DataInicial:=Req.ContentFields.Field('datainicial').AsDate;
      DataFinal  :=Req.ContentFields.Field('datafinal').AsDate;
      Where:=Where+' and (NFC_DTEMISSAO between :datainicial and :datafinal)';
    end else
    begin
      DataInicial:=0;
      DataFinal:=0;
    end;
    if NFC_CODIGO<>0         then Where:=Where+' and NFC_CODIGO=:codigo';
    if NFC_CHAVEACESSO<>''   then Where:=Where+' and NFC_CHAVEACESSO like :chave';
    if NFC_CLIENTE<>0        then Where:=Where+' and NFC_CLIENTE=:cliente';
    if NFC_NOME<>''          then Where:=Where+' and NFC_NOME like :nome';
    if (NFC_STATUS<>'') and (NFC_STATUS<>'T') then Where:=Where+' and NFC_STATUS=:status';
    if (NFC_CONTINGENCIA<>'') and (NFC_CONTINGENCIA<>'T') then Where:=Where+' and NFC_CONTINGENCIA=:contingencia';

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+NFC_CODIGO.ToString+', STATUS: '+NFC_STATUS+', NOME: '+NFC_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from NFCE '+
      'left join VENDEDORES on NFC_VENDEDOR=VEN_CODIGO '+
      'where '+Where+' order by NFC_CODIGO desc');
    if PorPeriodo then
    begin
      DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
      DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    end;
    if NFC_CODIGO<>0       then DM.Query1.ParamByName('codigo').AsInteger:=NFC_CODIGO;
    if NFC_CHAVEACESSO<>'' then DM.Query1.ParamByName('chave').AsString:='%'+NFC_CHAVEACESSO+'%';
    if NFC_CLIENTE<>0      then DM.Query1.ParamByName('cliente').AsInteger:=NFC_CLIENTE;
    if NFC_NOME<>''        then DM.Query1.ParamByName('nome').AsString:=UpperCase(NFC_NOME)+'%';
    if (NFC_STATUS<>'') and (NFC_STATUS<>'T') then DM.Query1.ParamByName('status').AsString:=NFC_STATUS;
    if (NFC_CONTINGENCIA<>'') and (NFC_CONTINGENCIA<>'T') then DM.Query1.ParamByName('contingencia').AsString:=NFC_CONTINGENCIA;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(listar) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var NFC_CODIGO: Integer;
begin
  try
    NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(visualizar) '+NFC_CODIGO.ToString);
    Result:=VisualizarNfce(DM,NFC_CODIGO);
    DM.TBNfce.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(visualizar) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ambiente (PAR_TIPOAMBIENTENFCE: 1 producao, 2 homologacao), tipo de emissao (1 normal, 9 contingencia off-line), dados da contingencia
//ligada, modelo, serie e se a empresa usa o leiaute da reforma tributaria. O CSC nao vai para o Angus.
begin
  try
    FormMain.Logar(PrefixLog+'(parametros)');
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select PAR_TIPOAMBIENTENFCE, PAR_NFCETIPOEMISSAO, PAR_NFCECONTINGENCIADATA, PAR_NFCECONTINGENCIAHORA, PAR_NFCECONTINGENCIAJUST, '+
      'PAR_NFCEMODELO, PAR_NFCESERIE, PAR_REFORMATRIBUTARIA from PARAMETROS where PAR_CODIGO=1';
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(parametros) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function InformarProtocolo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//InformarProtocoloDataEHoraDeAutorizacao1Click + FormNfceProtocolo: PROTOCOLO e DATAHORA (dd/mm/aaaa hh:mm:ss-ff:ff, 18 numeros), gravada
//como aaaa-mm-ddThh:mm:ss-ff:ff. Nao muda o status: a nota autorizada ainda precisa ser finalizada.
var
  NFC_CODIGO: Integer;
  Protocolo, Aux, ProtocoloDH: String;
begin
  try
    NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
    Protocolo:=SoDigitos(Req.ContentFields.Field('PROTOCOLO').AsString);
    Aux:=SoDigitos(Req.ContentFields.Field('DATAHORA').AsString);
    FormMain.Logar(PrefixLog+'(protocolo) '+NFC_CODIGO.ToString);

    AbrirNfce(DM,NFC_CODIGO);
    if DM.TBNfceNFC_STATUS.Value='F' then
    raise Exception.Create('Esta NFC-e já foi finalizada.');
    if DM.TBNfceNFC_STATUS.Value='C' then
    raise Exception.Create('Esta NFC-e já está cancelada.');
    if (DM.TBNfceNFC_STATUS.Value='A') and (Trim(DM.TBNfceNFC_PROTOCOLO.Value)<>'') then
    raise Exception.Create('Esta NFC-e já tem o protocolo informado.');
    if Protocolo='' then
    raise Exception.Create('Informe o protocolo de autorização.');
    if Length(Aux)<>18 then
    raise Exception.Create('Data e hora do protocolo inválida. Informe neste formato: DD/MM/AAAA HH:MM:SS-FF:FF.');

    ProtocoloDH:=Copy(Aux,5,4)+'-'+Copy(Aux,3,2)+'-'+Copy(Aux,1,2)+'T'+Copy(Aux,9,2)+':'+Copy(Aux,11,2)+':'+Copy(Aux,13,2)+'-'+
                 Copy(Aux,15,2)+':'+Copy(Aux,17,2);

    DM.TBNfce.Edit;
    DM.TBNfceNFC_PROTOCOLO.Value:=Copy(Protocolo,1,DM.TBNfceNFC_PROTOCOLO.Size);
    DM.TBNfceNFC_PROTOCOLODH.Value:=Copy(ProtocoloDH,1,DM.TBNfceNFC_PROTOCOLODH.Size);
    DM.TBNfceNFC_DTATUALIZACAO.Value:=Date;
    DM.TBNfceNFC_HRATUALIZACAO.Value:=Time;
    DM.TBNfceNFC_USUARIO.Value:=Copy(ApelidoUsuario(Req),1,DM.TBNfceNFC_USUARIO.Size);
    DM.TBNfce.Post;
    LogNfce(DM,NFC_CODIGO,'PROTOCOLO INFORMADO','Protocolo: '+Protocolo+#13#10+'Data/hora: '+ProtocoloDH,ApelidoUsuario(Req));

    Result:=VisualizarNfce(DM,NFC_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
      FormMain.Logar(PrefixLog+'(protocolo) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Movimentos(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//LocalizarNotaNoContasaReceber1Click/LocalizarNotaNaMovimentacaoDoEstoque1Click (so nota fora de aberto): contas a receber
//'NFCE-<codigo>/<parcela>' e movimentacoes do estoque 'NFCE-<codigo>'. Mesmas colunas da firenet/nfes (o Angus usa o NfesMovimentos).
var
  NFC_CODIGO: Integer;
  Documento: String;
begin
  try
    NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'('+Operacao+') '+NFC_CODIGO.ToString);
    AbrirNfce(DM,NFC_CODIGO);
    if DM.TBNfceNFC_STATUS.Value='A' then
    raise Exception.Create('NFC-e não finalizada ou não cancelada.');
    Documento:='NFCE-'+NFC_CODIGO.ToString;

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    if Operacao='receber' then
    DM.Query1.SQL.Add('select REE_CODIGO, REE_NUMDOCTO, REE_PARCELANUM, REE_PARCELAQTDE, REE_DTEMISSAO, REE_DTVENCIMENTO, '+
                      'REE_DTPAGAMENTO, REE_VALOR, REE_VALORPAGO, REE_STATUS, REE_CLIENTE, CLI_NOME, REE_DESCRICAO from RECEBER '+
                      'left join CLIENTES on REE_CLIENTE=CLI_CODIGO '+
                      'where REE_NUMDOCTO like :documento order by REE_NUMDOCTO, REE_DTVENCIMENTO') else
    DM.Query1.SQL.Add('select EST_CODIGO, EST_DATA, EST_PRODUTO, PRO_NOME, EST_TRANSACAO, EST_QUANTIDADE, EST_VALORUNIT, '+
                      'EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR, EST_ALMOXARIFADO, EST_DESCRICAO, EST_NUMDOCTO from ESTOQUE '+
                      'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
                      'where (EST_NUMDOCTO=:numdocto or EST_NUMDOCTO like :documento) order by EST_NUMDOCTO, EST_CODIGO desc');
    DM.Query1.ParamByName('documento').AsString:=Documento+'/%';
    if Operacao='estoque' then
    DM.Query1.ParamByName('numdocto').AsString:=Documento;
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONArray);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### ARQUIVOS XML #######

function NomeSeguro(const Nome: String): Boolean;
//so o nome do arquivo, sem pasta (evita sair da pasta das NFC-e).
begin
  Result:=(Nome<>'') and (Nome=ExtractFileName(Nome)) and (Pos('..',Nome)=0) and (Pos(':',Nome)=0);
end;

function ChaveNfce(DM: TDMFirenet): String;
begin
  Result:=Trim(DM.TBNfceNFC_CHAVEACESSO.Value);
  if Result='' then
  raise Exception.Create('Esta NFC-e não tem chave de acesso.');
end;

function Arquivos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op arquivos (FormNfceArquivosXML): NFC_CODIGO. Os <chave>*.xml da pasta do mes da emissao. Devolve [{NOME, TAMANHO, DATA}].
var
  Lista: TJSONArray;
  Item: TJSONObject;
  Pasta, Arq: String;
begin
  Lista:=nil;
  try
    AbrirNfce(DM,SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString));
    Pasta:=PastaNfce(Empresa,DM.TBNfceNFC_DTEMISSAO.Value);
    Lista:=TJSONArray.Create;
    if TDirectory.Exists(Pasta) then
    for Arq in TDirectory.GetFiles(Pasta,ChaveNfce(DM)+'*.xml') do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('NOME',ExtractFileName(Arq));
      Item.AddPair('TAMANHO',TJSONNumber.Create(TFile.GetSize(Arq)));
      Item.AddPair('DATA',FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss',TFile.GetLastWriteTime(Arq)));
      Lista.AddElement(Item);
    end;
    Result:=RetornoOK(Lista);
    Lista:=nil;
  except on ex:Exception do
    begin
      FreeAndNil(Lista);
      FormMain.Logar(PrefixLog+'(arquivos) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ArquivoXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op xml: NFC_CODIGO e NOME (um dos arquivos da op arquivos). Devolve {NOME, ARQUIVO (base64)}.
var
  Retorno: TJSONObject;
  Nome, Arq: String;
begin
  try
    AbrirNfce(DM,SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString));
    Nome:=Trim(Req.ContentFields.Field('NOME').AsString);
    if not (NomeSeguro(Nome) and SameText(ExtractFileExt(Nome),'.xml') and Nome.StartsWith(ChaveNfce(DM))) then
    raise Exception.Create('Arquivo inválido.');
    Arq:=PastaNfce(Empresa,DM.TBNfceNFC_DTEMISSAO.Value)+Nome;
    if not TFile.Exists(Arq) then
    raise Exception.Create('Arquivo não encontrado: '+Nome);
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('NOME',Nome);
    Retorno.AddPair('ARQUIVO',FileToBase64(Arq));
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(xml) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ZipNfce(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op zip (SalvarZIPXMLsComo1Click): os <chave>-procNFCe.*, -procCancNFCe.* e -procInutNFCe.* da nota, so fora de aberto. Devolve {NOME, ARQUIVO}.
const Mascaras: array[0..2] of String = ('-procNFCe.*','-procCancNFCe.*','-procInutNFCe.*');
var
  Retorno: TJSONObject;
  Chave, Pasta, Arq, Mascara: String;
  Stream: TMemoryStream;
  Zip: TZipFile;
  Total: Integer;
begin
  try
    AbrirNfce(DM,SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString));
    if DM.TBNfceNFC_STATUS.Value='A' then
    raise Exception.Create('NFC-e não finalizada, cancelada ou inutilizada.');
    Chave:=ChaveNfce(DM);
    Pasta:=PastaNfce(Empresa,DM.TBNfceNFC_DTEMISSAO.Value);
    if not TDirectory.Exists(Pasta) then
    raise Exception.Create('O repositório desta NFC-e não foi localizado.');

    Total:=0;
    Stream:=TMemoryStream.Create;
    try
      Zip:=TZipFile.Create;
      try
        Zip.Open(Stream,zmWrite);
        for Mascara in Mascaras do
        for Arq in TDirectory.GetFiles(Pasta,Chave+Mascara) do
        begin
          Zip.Add(Arq,ExtractFileName(Arq));
          Inc(Total);
        end;
        Zip.Close;
      finally
        Zip.Free;
      end;
      if Total=0 then
      raise Exception.Create('Nenhum arquivo XML desta NFC-e foi encontrado no servidor.');
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('NOME',Chave+'.zip');
      Retorno.AddPair('ARQUIVO',StreamToBase64(Stream));
    finally
      Stream.Free;
    end;
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(zip) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AssociarXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op associarxml (AssociarArquivoXMLBaixado1Click): NFC_CODIGO e o arquivo XML (FormData, ate 5 MB). So nota fora de aberto. O nome sai
//do status: F = <chave>-procNFCe.xml, C = <chave>-procCancNFCe.xml, I = <chave>-procInutNFCe.xml, e nao pode existir na pasta. A chave
//de acesso tem de estar no XML (VerificarChaveAcessoXML do Firenet); no da inutilizacao, que nao tem a chave, o numero da NFC-e tem de
//estar na faixa (nNFIni..nNFFin). Devolve a lista dos arquivos (op arquivos).
var
  Stream: TStream;
  Dados: TBytes;
  XML, Chave, Pasta, Arquivo: String;
  MIni, MFin: TMatch;
  Numero: Integer;
begin
  try
    AbrirNfce(DM,SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString));
    Chave:=ChaveNfce(DM);
    if DM.TBNfceNFC_STATUS.Value='F' then Arquivo:=Chave+'-procNFCe.xml' else
    if DM.TBNfceNFC_STATUS.Value='C' then Arquivo:=Chave+'-procCancNFCe.xml' else
    if DM.TBNfceNFC_STATUS.Value='I' then Arquivo:=Chave+'-procInutNFCe.xml' else
    raise Exception.Create('Esta NFC-e ainda está em aberto.');

    Pasta:=PastaNfce(Empresa,DM.TBNfceNFC_DTEMISSAO.Value);
    if TFile.Exists(Pasta+Arquivo) then
    raise Exception.Create('Já existe um arquivo associado a essa NFC-e ('+Arquivo+').');

    if (Req.RawWebRequest.Files.Count=0) or (Req.RawWebRequest.Files[0].Stream.Size<=0) then
    raise Exception.Create('Selecione o arquivo XML.');
    Stream:=Req.RawWebRequest.Files[0].Stream;
    if Stream.Size>TamanhoMaximoXML then
    raise Exception.Create('Arquivo muito grande para um XML de NFC-e.');
    SetLength(Dados,Stream.Size);
    Stream.Position:=0;
    Stream.ReadBuffer(Dados[0],Length(Dados));
    XML:=TEncoding.UTF8.GetString(Dados);

    if DM.TBNfceNFC_STATUS.Value='I' then
    begin
      Numero:=DM.TBNfceNFC_CODIGO.Value;
      MIni:=TRegEx.Match(XML,'<(?:\w+:)?nNFIni>\s*(\d+)\s*<',[roIgnoreCase]);
      MFin:=TRegEx.Match(XML,'<(?:\w+:)?nNFFin>\s*(\d+)\s*<',[roIgnoreCase]);
      if not (MIni.Success and MFin.Success and (StrToIntDef(MIni.Groups[1].Value,0)<=Numero) and (StrToIntDef(MFin.Groups[1].Value,0)>=Numero)) then
      raise Exception.Create('O número desta NFC-e não está na faixa de inutilização do XML.');
    end else
    if Pos(Chave,XML)=0 then
    raise Exception.Create('A chave de acesso contida no XML é diferente da chave de acesso da NFC-e selecionada.');

    if not ForceDirectories(Pasta) then
    raise Exception.Create('Não foi possível criar a pasta da NFC-e.');
    TFile.WriteAllBytes(Pasta+Arquivo,Dados);
    FormMain.Logar(PrefixLog+'(associarxml) '+DM.TBNfceNFC_CODIGO.AsString+': '+Arquivo+' por '+ApelidoUsuario(Req));
    Result:=Arquivos(DM,Req,Empresa);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(associarxml) '+ex.Message);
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

function RegistroNfce(DM: TDMFirenet): TJSONObject;
//a NFC-e atual da TBNfce com os itens (ITENS), as formas de pagamento (PAGAMENTOS) e os logs da SEFAZ (LOGS, os mais recentes primeiro).
begin
  AbrirItensNfce(DM);
  AbrirPagamentosNfce(DM);
  Result:=DM.TBNfce.ToJSONObject;
  Result.AddPair('ITENS',DM.TBNfceItens.ToJSONArray);
  Result.AddPair('PAGAMENTOS',DM.TBNfcePagamentos.ToJSONArray);
  DM.TBNfceItens.Close;
  DM.TBNfcePagamentos.Close;

  DM.Query1.Close;
  DM.Query1.SQL.Text:='select NCL_CODIGO, NCL_DATA, NCL_HORA, NCL_NOME, NCL_DESCRICAO, NCL_USUARIO from NFCELOGS where NCL_NFCE=:codigo order by NCL_CODIGO desc';
  DM.Query1.ParamByName('codigo').AsInteger:=DM.TBNfceNFC_CODIGO.Value;
  DM.Query1.Open;
  Result.AddPair('LOGS',DM.Query1.ToJSONArray);
  DM.Query1.Close;
end;

function VisualizarNfce(DM: TDMFirenet; NFC_CODIGO: Integer): TJSONObject;
begin
  AbrirNfce(DM,NFC_CODIGO);
  Result:=RetornoOK(RegistroNfce(DM));
end;

end.
