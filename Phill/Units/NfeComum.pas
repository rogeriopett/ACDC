//Atualizacoes:
//2026.12.03 - Criada: rotinas comuns da NFe no Phill pela NFe_Util da FlexDocs (COM): certificado da empresa (tabela CERTIFICADOS)
//             no formato da NFe_Util, proxy e chave de acesso da nota nova (TBNfeAfterPost do DataMod do Firenet).
//2026.12.03 - Numero da NFe: fica o do GEN_NFE (InsertSQL da UPNfe), sem a tabela NFECODIGO do Firenet (resto do tempo do IBX, por
//             decisao do usuario); GerarNumeroChaveNfe virou GerarChaveNovaNfe, que so cria a chave com esse numero.
//2026.12.03 - PastaNfe: pasta dos XMLs da empresa no Phill (PASTA_EMPRESAS\<EMP_CODIGO>\nfes\<ano>\<mes com 2 digitos>\).
//2026.12.07 - PastaDFe: pasta dos XMLs de qualquer documento fiscal (nfes, nfces, nfses, ctes, mdfes); o PastaNfe usa ela.
//2026.12.08 - PastaEmpresa: pasta da empresa no Phill (PASTA_EMPRESAS\<EMP_CODIGO>\), separada do PastaDFe para as fotos dos produtos.
unit NfeComum;

//##############################################################################
// A NFe_Util e COM: cada requisicao do Horse roda numa thread, entao quem     //
// cria o CoUtil chama o IniciarCOM/FinalizarCOM (CoInitializeEx/CoUninit.).   //
// O certificado vai pela memoria (opcao CERTIFICADO|<pfx base64>|<senha> da   //
// FlexDocs), sem instalar no Windows: cada empresa usa o seu.                 //
//##############################################################################

interface

uses System.SysUtils, DataModFirenet;

function NomeCertificadoFlexDocs(DM: TDMFirenet): String;
function ProxyNFe(DM: TDMFirenet): String;
procedure IniciarCOM;
procedure FinalizarCOM;
procedure GerarChaveNovaNfe(DM: TDMFirenet);
procedure CriarChaveNfe(DM: TDMFirenet);
function PastaNfe(const Empresa: String; Emissao: TDate): String;
function PastaDFe(const Empresa, Tipo: String; Emissao: TDate): String;
function PastaEmpresa(const Empresa: String): String;

const
  CodigoSegurancaNFE=2412; //o mesmo do DataMod do Firenet: compoe o codigo numerico da chave de acesso.

implementation
uses System.NetEncoding, Winapi.ActiveX, FireDAC.Comp.Client, NFe_Util_2G_TLB, Main, DataModAngus;

function Digitos(const Texto: String): String;
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(Texto) do
    if CharInSet(Texto[i],['0'..'9']) then Result:=Result+Texto[i];
end;

function PastaNfe(const Empresa: String; Emissao: TDate): String;
//pasta dos XMLs das NFe da empresa (EMP_HASH) no mes da emissao: PASTA_EMPRESAS\<EMP_CODIGO do angus.fdb>\nfes\<ano>\<mes>\, com o
//mes com 2 digitos (03), padrao do Angus (o repositorio do Firenet usa o mes sem o zero). Nao cria a pasta.
begin
  Result:=PastaDFe(Empresa,'nfes',Emissao);
end;

function PastaEmpresa(const Empresa: String): String;
//pasta da empresa (EMP_HASH) no Phill: PASTA_EMPRESAS\<EMP_CODIGO do angus.fdb>\. Nao cria a pasta.
var
  DMA: TDMAngus;
  Codigo: Integer;
begin
  Codigo:=0;
  DMA:=TDMAngus.Create(nil);
  try
    DMA.Query1.Close;
    DMA.Query1.SQL.Text:='select EMP_CODIGO from EMPRESAS where EMP_HASH=:hash';
    DMA.Query1.ParamByName('hash').AsString:=Empresa;
    DMA.Query1.Open;
    if not DMA.Query1.IsEmpty then Codigo:=DMA.Query1.FieldByName('EMP_CODIGO').AsInteger;
    DMA.Query1.Close;
  finally
    DMA.Free;
  end;
  if Codigo=0 then
  raise Exception.Create('Empresa não encontrada.');
  Result:=IncludeTrailingPathDelimiter(PASTA_EMPRESAS)+IntToStr(Codigo)+PathDelim;
end;

function PastaDFe(const Empresa, Tipo: String; Emissao: TDate): String;
//pasta dos XMLs do documento fiscal (Tipo = nfes, nfces, nfses, ctes ou mdfes) da empresa no mes: PASTA_EMPRESAS\<EMP_CODIGO>\<Tipo>\<ano>\<mes>\.
var A, M, D: Word;
begin
  DecodeDate(Emissao,A,M,D);
  Result:=PastaEmpresa(Empresa)+Tipo+PathDelim+IntToStr(A)+PathDelim+Format('%.2d',[M])+PathDelim;
end;

procedure IniciarCOM;
begin
  CoInitializeEx(nil,COINIT_APARTMENTTHREADED);
end;

procedure FinalizarCOM;
begin
  CoUninitialize;
end;

function NomeCertificadoFlexDocs(DM: TDMFirenet): String;
//certificado A1 da empresa (CERTIFICADOS, CER_CODIGO=1) no parametro NomeCertificado da NFe_Util: CERTIFICADO|<pfx em base64>|<senha>.
//Igual ao NomeCertificadoFlexDocs do FuncoesFirenet do Firenet. Nunca vai para o log nem para o Angus.
var
  Qry: TFDQuery;
  Dados: TBytes;
  Senha: String;
  Codificador: TBase64Encoding;
begin
  Qry:=TFDQuery.Create(nil);
  try
    Qry.Connection:=DM.FDConnection1;
    Qry.SQL.Text:='select CER_ARQUIVO, CER_SENHA from CERTIFICADOS where CER_CODIGO=1';
    Qry.Open;
    if Qry.IsEmpty or Qry.FieldByName('CER_ARQUIVO').IsNull then
    raise Exception.Create('A empresa não tem certificado digital. Envie o arquivo .pfx na tela Certificado Digital.');
    Dados:=Qry.FieldByName('CER_ARQUIVO').AsBytes;
    Senha:=Qry.FieldByName('CER_SENHA').AsString;
    Qry.Close;
  finally
    Qry.Free;
  end;

  //o "|" separa as partes do parametro.
  if Pos('|',Senha)>0 then
  raise Exception.Create('A senha do certificado digital tem o caractere "|", que a NFe_Util não aceita. Gere o certificado com outra senha.');

  Codificador:=TBase64Encoding.Create(0); //sem quebra de linha.
  try
    Result:='CERTIFICADO|'+Codificador.EncodeBytesToString(Dados)+'|'+Senha;
  finally
    Codificador.Free;
  end;
end;

function ProxyNFe(DM: TDMFirenet): String;
//endereco:porta do proxy dos parametros (PAR_PROXY=S), como no Firenet. Chamar depois do AbrirEmpresaParametros.
begin
  Result:='';
  if DM.TBParametrosPAR_PROXY.Value='S' then
  Result:=DM.TBParametrosPAR_PROXYENDERECO.Value+':'+IntToStr(DM.TBParametrosPAR_PROXYPORTA.Value);
end;

procedure CriarChaveNfe(DM: TDMFirenet);
//chave de acesso e codigo numerico da nota atual do DM.TBNfe (que precisa estar em Edit ou Insert), pela CriaChaveNFe2G da NFe_Util.
//Composicao: UF do emitente, ano e mes da emissao, CNPJ do emitente, modelo, serie, numero (NFE_CODIGO), tipo de emissao e codigo
//numerico. Port do RecriarChavedeAcesso1Click/TBNfeAfterPost do Firenet.
var
  U: NFe_Util_2G_Interface;
  MsgResultado, cNF, cDV, ChaveNFe: WideString;
  Emissao: String;
  I: Integer;
begin
  DM.AbrirEmpresaParametros;
  Emissao:=FormatDateTime('dd"/"mm"/"yy',DM.TBNfeNFE_DTEMISSAO.Value);
  MsgResultado:='';
  cNF:='';
  cDV:='';
  ChaveNFe:='';
  IniciarCOM;
  try
    U:=CoUtil.Create;
    try
      I:=U.CriaChaveNFe2G(IntToStr(DM.TBEmpresaEMP_ESTADOCODIGO.Value),
                          Copy(Emissao,7,2), //ano.
                          Copy(Emissao,4,2), //mes.
                          Digitos(DM.TBEmpresaEMP_CNPJ.Value),
                          IntToStr(DM.TBNfeNFE_MODELO.Value),
                          IntToStr(DM.TBNfeNFE_SERIE.Value),
                          IntToStr(DM.TBNfeNFE_CODIGO.Value),
                          Copy(DM.TBNfeNFE_TIPOEMISSAO.Value,1,1),
                          IntToStr(CodigoSegurancaNFE),
                          MsgResultado,
                          cNF,
                          cDV,
                          ChaveNFe);
    finally
      U:=nil;
    end;
  finally
    FinalizarCOM;
  end;
  if I<>5601 then
  raise Exception.Create('Erro na criação da chave de acesso da NFe '+IntToStr(DM.TBNfeNFE_CODIGO.Value)+'. Confira o estado (código IBGE) '+
                         'e o CNPJ da empresa, o modelo, a série e o tipo de emissão nos parâmetros. '+String(MsgResultado));
  DM.TBNfeNFE_CHAVEACESSO.Value:=ChaveNFe;
  DM.TBNfeNFE_CODIGONUMERICO.Value:=cNF;
end;

procedure GerarChaveNovaNfe(DM: TDMFirenet);
//chave de acesso da nota nova, logo depois do Post da inclusao: o numero da NFe (NFE_CODIGO) compoe a chave e so existe depois do
//Post (GEN_NFE no InsertSQL, devolvido pelo RETURNING). O Firenet faz o mesmo no TBNfeAfterPost (la ainda com a tabela NFECODIGO).
//Sem a chave (erro na NFe_Util), a nota fica gravada e o erro e devolvido: corrigir e usar Recriar chave de acesso.
var ErroChave: String;
begin
  if DM.TBNfeNFE_CODIGO.IsNull or (DM.TBNfeNFE_CODIGO.Value=0) then
  raise Exception.Create('A NFe foi gravada sem número: não foi possível criar a chave de acesso.');
  DM.TBNfe.Edit;
  ErroChave:='';
  try
    CriarChaveNfe(DM);
  except on ex:Exception do
    ErroChave:=ex.Message;
  end;
  DM.TBNfe.Post;
  if ErroChave<>'' then
  raise Exception.Create(ErroChave+' A nota foi gravada com o número '+IntToStr(DM.TBNfeNFE_CODIGO.Value)+': corrija e use Recriar chave de acesso.');
end;

end.
