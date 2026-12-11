//Atualizacoes:
//2026.12.08 - Criada: fotos do produto (port do FormProdutosFotos do Firenet, com o envio do Cliff como base), ops de firenet/produtos.
unit ProdutosFotos;

//##############################################################################
// Fotos do produto no Angus (FormProdutosFotos do Firenet).                  //
// Pasta: PASTA_EMPRESAS\<EMP_CODIGO>\produtos\<produto com 8 digitos>\       //
// <PAR_PASTAHIGH ou high> e <PAR_PASTALOW ou low>. O PAR_LOCALFOTOSPRODUTOS  //
// e a pasta do Firenet desktop e nao vale no servidor do Phill.              //
// Arquivo: <produto 8 digitos><PRF_CODIGO 6 digitos>.jpg, como no Firenet;   //
// PNG e convertido para JPG. As duas copias sao reduzidas pelo ResizeImage   //
// (PAR_HIGHWIDTH e PAR_LOWWIDTH).                                            //
// As imagens vao para o front em base64 (as rotas sao privadas, o navegador  //
// nao manda o token num <img src>): a lista leva a miniatura (low) e a op    //
// foto devolve a grande (high).                                              //
// Ops: fotos e foto (livres), inserirfoto, excluirfoto, fotoprincipal e      //
// descricaofoto (registradas no Firenet.Produtos).                           //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Fotos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Foto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InserirFoto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ExcluirFoto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function FotoPrincipal(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function DescricaoFoto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

function PastaFotos(DM: TDMFirenet; const Empresa: String; Produto: Integer; Alta: Boolean): String;

implementation
uses System.Classes, System.IOUtils, System.NetEncoding, Vcl.Graphics, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage,
  Main, Funcoes, NfeComum, ImageUtils;

const
  PrefixLog='PRODUTOS.FOTOS: ';
  TamanhoMaximo=10*1024*1024; //10 MB por foto.

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

procedure AbrirParametros(DM: TDMFirenet);
begin
  DM.TBParametros.Close;
  DM.TBParametros.ParamByName('codigo').AsInteger:=1;
  DM.TBParametros.Open;
end;

function NomePasta(const Valor, Padrao: String): String;
//so o nome da pasta (o parametro nao pode levar para fora da pasta do produto).
begin
  Result:=Trim(ExtractFileName(Trim(Valor)));
  if (Result='') or (Result='.') or (Result='..') then Result:=Padrao;
end;

function PastaFotos(DM: TDMFirenet; const Empresa: String; Produto: Integer; Alta: Boolean): String;
//pasta das fotos do produto: Alta = PAR_PASTAHIGH (high), senao PAR_PASTALOW (low). Nao cria a pasta.
var Sub: String;
begin
  AbrirParametros(DM);
  if Alta then Sub:=NomePasta(DM.TBParametrosPAR_PASTAHIGH.Value,'high') else
  Sub:=NomePasta(DM.TBParametrosPAR_PASTALOW.Value,'low');
  Result:=PastaEmpresa(Empresa)+'produtos'+PathDelim+AT(IntToStr(Produto),'0',8,taRight)+PathDelim+Sub+PathDelim;
end;

function ArquivoBase64(const Caminho: String): String;
var B64: TBase64Encoding;
begin
  Result:='';
  if not FileExists(Caminho) then Exit;
  B64:=TBase64Encoding.Create(0); //sem quebras de linha.
  try
    Result:=B64.EncodeBytesToString(TFile.ReadAllBytes(Caminho));
  finally
    B64.Free;
  end;
end;

function ApelidoUsuario(Req: THorseRequest): String;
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

function ListaFotos(DM: TDMFirenet; const Empresa: String; Produto: Integer): TJSONObject;
//fotos do produto, a principal primeiro, com a miniatura (pasta low) em base64.
var
  Lista: TJSONArray;
  Item: TJSONObject;
  PastaL: String;
begin
  PastaL:=PastaFotos(DM,Empresa,Produto,False);
  Lista:=TJSONArray.Create;
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select PRF_CODIGO, PRF_ARQUIVO, PRF_DESCRICAO, PRF_PRINCIPAL from PRODUTOSFOTOS '+
                        'where PRF_PRODUTO=:produto order by PRF_PRINCIPAL desc, PRF_CODIGO';
    DM.Query1.ParamByName('produto').AsInteger:=Produto;
    DM.Query1.Open;
    while not DM.Query1.Eof do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('PRF_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('PRF_CODIGO').AsInteger));
      Item.AddPair('PRF_ARQUIVO',DM.Query1.FieldByName('PRF_ARQUIVO').AsString);
      Item.AddPair('PRF_DESCRICAO',DM.Query1.FieldByName('PRF_DESCRICAO').AsString);
      Item.AddPair('PRF_PRINCIPAL',DM.Query1.FieldByName('PRF_PRINCIPAL').AsString);
      Item.AddPair('MINIATURA',ArquivoBase64(PastaL+ExtractFileName(DM.Query1.FieldByName('PRF_ARQUIVO').AsString)));
      Lista.AddElement(Item);
      DM.Query1.Next;
    end;
    DM.Query1.Close;
  except
    Lista.Free;
    raise;
  end;
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Lista);
end;

procedure SalvarJpg(Dados: TMemoryStream; const Extensao, Destino: String);
//grava a foto recebida como JPG (o PNG e convertido).
var
  Png: TPngImage;
  Bmp: TBitmap;
  Jpg: TJPEGImage;
begin
  Dados.Position:=0;
  if Extensao='.png' then
  begin
    Png:=TPngImage.Create;
    Bmp:=TBitmap.Create;
    Jpg:=TJPEGImage.Create;
    try
      Png.LoadFromStream(Dados);
      Bmp.Assign(Png);
      Jpg.Assign(Bmp);
      Jpg.CompressionQuality:=90;
      Jpg.SaveToFile(Destino);
    finally
      Jpg.Free;
      Bmp.Free;
      Png.Free;
    end;
  end else
  Dados.SaveToFile(Destino);
end;

function DadosFoto(DM: TDMFirenet; Codigo: Integer; out Produto: Integer; out Arquivo: String): Boolean;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select PRF_PRODUTO, PRF_ARQUIVO from PRODUTOSFOTOS where PRF_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  Result:=not DM.Query1.IsEmpty;
  Produto:=DM.Query1.FieldByName('PRF_PRODUTO').AsInteger;
  Arquivo:=ExtractFileName(DM.Query1.FieldByName('PRF_ARQUIVO').AsString);
  DM.Query1.Close;
end;

function Fotos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op fotos: PRO_CODIGO.
var PRO_CODIGO: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    if PRO_CODIGO=0 then raise Exception.Create('Produto não informado.');
    Result:=ListaFotos(DM,Req.ContentFields.Field('empresa').AsString,PRO_CODIGO);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(fotos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Foto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op foto: PRF_CODIGO. Devolve a foto grande (high; sem ela, a low) em base64.
var
  PRF_CODIGO, Produto: Integer;
  Arquivo, Empresa, Base64: String;
  Msg: TJSONObject;
begin
  try
    PRF_CODIGO:=SoNumeros(Req.ContentFields.Field('PRF_CODIGO').AsString);
    Empresa:=Req.ContentFields.Field('empresa').AsString;
    if not DadosFoto(DM,PRF_CODIGO,Produto,Arquivo) then raise Exception.Create('Foto não encontrada.');
    if Arquivo='' then raise Exception.Create('Foto sem arquivo.');

    Base64:=ArquivoBase64(PastaFotos(DM,Empresa,Produto,True)+Arquivo);
    if Base64='' then Base64:=ArquivoBase64(PastaFotos(DM,Empresa,Produto,False)+Arquivo);
    if Base64='' then raise Exception.Create('Arquivo da foto não foi localizado.');

    Msg:=TJSONObject.Create;
    Msg.AddPair('NOME',Arquivo);
    Msg.AddPair('TIPO','image/jpeg');
    Msg.AddPair('ARQUIVO',Base64);
    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Msg);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(foto) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function InserirFoto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op inserirfoto: PRO_CODIGO + o arquivo (JPG ou PNG, um por requisicao). Como no InserirRegistro1Click do Firenet: cria o
//registro (codigo do GEN_PRODUTOSFOTOS), grava a foto nas pastas high e low com o nome <produto><codigo>.jpg e reduz as duas.
//A primeira foto do produto ja fica como principal.
var
  PRO_CODIGO, PRF_CODIGO: Integer;
  Empresa, Extensao, Arquivo, PastaH, PastaL, Apelido: String;
  Dados: TMemoryStream;
  Primeira: Boolean;
begin
  Dados:=TMemoryStream.Create;
  PRF_CODIGO:=0;
  Arquivo:='';
  PastaH:='';
  PastaL:='';
  try
    try
      PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
      Empresa:=Req.ContentFields.Field('empresa').AsString;
      if PRO_CODIGO=0 then raise Exception.Create('Produto não informado.');
      if Req.RawWebRequest.Files.Count=0 then raise Exception.Create('Escolha a foto.');

      Extensao:=LowerCase(ExtractFileExt(Req.RawWebRequest.Files[0].FileName));
      if (Extensao<>'.jpg') and (Extensao<>'.jpeg') and (Extensao<>'.png') then
      raise Exception.Create('A foto deve ser JPG ou PNG.');
      Dados.CopyFrom(Req.RawWebRequest.Files[0].Stream,0);
      if Dados.Size=0 then raise Exception.Create('Arquivo vazio.');
      if Dados.Size>TamanhoMaximo then raise Exception.Create('A foto passa de 10 MB.');

      DM.Query1.Close;
      DM.Query1.SQL.Text:='select PRO_CODIGO, (select count(*) from PRODUTOSFOTOS where PRF_PRODUTO=PRO_CODIGO) as FOTOS '+
                          'from PRODUTOS where PRO_CODIGO=:produto';
      DM.Query1.ParamByName('produto').AsInteger:=PRO_CODIGO;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then raise Exception.Create('Produto não encontrado.');
      Primeira:=DM.Query1.FieldByName('FOTOS').AsInteger=0;
      DM.Query1.Close;

      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(inserirfoto) produto '+PRO_CODIGO.ToString+' por '+Apelido);

      PastaH:=PastaFotos(DM,Empresa,PRO_CODIGO,True);
      PastaL:=PastaFotos(DM,Empresa,PRO_CODIGO,False);
      if not ForceDirectories(PastaH) then raise Exception.Create('Não foi possível criar a pasta das fotos.');
      if not ForceDirectories(PastaL) then raise Exception.Create('Não foi possível criar a pasta das fotos.');

      //cria o registro antes para pegar o codigo do generator.
      DM.TBProdutosFotos.Close;
      DM.TBProdutosFotos.ParamByName('PRO_CODIGO').AsInteger:=PRO_CODIGO;
      DM.TBProdutosFotos.Open;
      DM.TBProdutosFotos.Insert;
      DM.TBProdutosFotosPRF_PRODUTO.Value:=PRO_CODIGO;
      DM.TBProdutosFotosPRF_ARQUIVO.Value:='';
      DM.TBProdutosFotosPRF_DESCRICAO.Value:='FOTO';
      if Primeira then DM.TBProdutosFotosPRF_PRINCIPAL.Value:='S' else DM.TBProdutosFotosPRF_PRINCIPAL.Value:='N';
      DM.TBProdutosFotosPRF_DTCADASTRO.Value:=Date;
      DM.TBProdutosFotosPRF_HRCADASTRO.Value:=Time;
      DM.TBProdutosFotosPRF_DTATUALIZACAO.Value:=Date;
      DM.TBProdutosFotosPRF_HRATUALIZACAO.Value:=Time;
      DM.TBProdutosFotosPRF_USUARIO.Value:=Apelido;
      DM.TBProdutosFotos.Post;
      PRF_CODIGO:=DM.TBProdutosFotosPRF_CODIGO.Value;

      Arquivo:=AT(IntToStr(PRO_CODIGO),'0',8,taRight)+AT(IntToStr(PRF_CODIGO),'0',6,taRight)+'.jpg';

      //grava nas pastas high e low e reduz as duas.
      SalvarJpg(Dados,Extensao,PastaH+Arquivo);
      TFile.Copy(PastaH+Arquivo,PastaL+Arquivo,True);
      ResizeImage(PastaH+Arquivo,DM.TBParametrosPAR_HIGHWIDTH.Value);
      ResizeImage(PastaL+Arquivo,DM.TBParametrosPAR_LOWWIDTH.Value);

      DM.TBProdutosFotos.Edit;
      DM.TBProdutosFotosPRF_ARQUIVO.Value:=Arquivo;
      DM.TBProdutosFotosPRF_DESCRICAO.Value:=Arquivo;
      DM.TBProdutosFotos.Post;
      DM.TBProdutosFotos.Close;
      PRF_CODIGO:=0; //gravou tudo.

      Result:=ListaFotos(DM,Empresa,PRO_CODIGO);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(inserirfoto) exception: '+ex.Message);
        //registro criado sem a foto gravada: tira o registro e os arquivos.
        if PRF_CODIGO<>0 then
        try
          DM.TBProdutosFotos.Cancel;
          if FileExists(PastaH+Arquivo) then DeleteFile(PastaH+Arquivo);
          if FileExists(PastaL+Arquivo) then DeleteFile(PastaL+Arquivo);
          DM.Query1.Close;
          DM.Query1.SQL.Text:='delete from PRODUTOSFOTOS where PRF_CODIGO=:codigo';
          DM.Query1.ParamByName('codigo').AsInteger:=PRF_CODIGO;
          DM.Query1.ExecSQL;
        except on ex2:Exception do
          FormMain.Logar(PrefixLog+'(inserirfoto) desfazer: '+ex2.Message);
        end;
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Dados.Free;
  end;
end;

function ExcluirFoto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op excluirfoto: PRF_CODIGO. Como no Firenet: apaga os arquivos (high e low) e so tira o registro se eles sairam.
var
  PRF_CODIGO, Produto: Integer;
  Arquivo, Empresa, PastaH, PastaL: String;
begin
  try
    PRF_CODIGO:=SoNumeros(Req.ContentFields.Field('PRF_CODIGO').AsString);
    Empresa:=Req.ContentFields.Field('empresa').AsString;
    if not DadosFoto(DM,PRF_CODIGO,Produto,Arquivo) then raise Exception.Create('Foto não encontrada.');
    FormMain.Logar(PrefixLog+'(excluirfoto) '+PRF_CODIGO.ToString+' '+Arquivo);

    if Arquivo<>'' then
    begin
      PastaH:=PastaFotos(DM,Empresa,Produto,True);
      PastaL:=PastaFotos(DM,Empresa,Produto,False);
      if FileExists(PastaH+Arquivo) then DeleteFile(PastaH+Arquivo);
      if FileExists(PastaL+Arquivo) then DeleteFile(PastaL+Arquivo);
      if FileExists(PastaH+Arquivo) or FileExists(PastaL+Arquivo) then
      raise Exception.Create('Não foi possível eliminar a foto.');
    end;

    DM.Query1.Close;
    DM.Query1.SQL.Text:='delete from PRODUTOSFOTOS where PRF_CODIGO=:codigo';
    DM.Query1.ParamByName('codigo').AsInteger:=PRF_CODIGO;
    DM.Query1.ExecSQL;

    Result:=ListaFotos(DM,Empresa,Produto);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(excluirfoto) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function FotoPrincipal(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op fotoprincipal: PRF_CODIGO. Como no DefinirComoFotoPrincipal1Click: tira de todas as fotos do produto e poe so nesta.
var
  PRF_CODIGO, Produto: Integer;
  Arquivo, Empresa: String;
begin
  try
    PRF_CODIGO:=SoNumeros(Req.ContentFields.Field('PRF_CODIGO').AsString);
    Empresa:=Req.ContentFields.Field('empresa').AsString;
    if not DadosFoto(DM,PRF_CODIGO,Produto,Arquivo) then raise Exception.Create('Foto não encontrada.');
    FormMain.Logar(PrefixLog+'(fotoprincipal) '+PRF_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='update PRODUTOSFOTOS set PRF_PRINCIPAL=''N'' where PRF_PRODUTO=:produto';
    DM.Query1.ParamByName('produto').AsInteger:=Produto;
    DM.Query1.ExecSQL;

    DM.Query1.Close;
    DM.Query1.SQL.Text:='update PRODUTOSFOTOS set PRF_PRINCIPAL=''S'', PRF_DTATUALIZACAO=:data, PRF_HRATUALIZACAO=:hora, '+
                        'PRF_USUARIO=:usuario where PRF_CODIGO=:codigo';
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=ApelidoUsuario(Req);
    DM.Query1.ParamByName('codigo').AsInteger:=PRF_CODIGO;
    DM.Query1.ExecSQL;

    Result:=ListaFotos(DM,Empresa,Produto);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(fotoprincipal) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function DescricaoFoto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op descricaofoto: PRF_CODIGO e PRF_DESCRICAO (o DBEdit1 do FormProdutosFotos).
var
  PRF_CODIGO, Produto: Integer;
  Arquivo, Empresa, Descricao: String;
begin
  try
    PRF_CODIGO:=SoNumeros(Req.ContentFields.Field('PRF_CODIGO').AsString);
    Empresa:=Req.ContentFields.Field('empresa').AsString;
    Descricao:=Copy(San(Req.ContentFields.Field('PRF_DESCRICAO').AsString),1,80);
    Obrigatorio(Descricao,'Descrição');
    if not DadosFoto(DM,PRF_CODIGO,Produto,Arquivo) then raise Exception.Create('Foto não encontrada.');
    FormMain.Logar(PrefixLog+'(descricaofoto) '+PRF_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='update PRODUTOSFOTOS set PRF_DESCRICAO=:descricao, PRF_DTATUALIZACAO=:data, PRF_HRATUALIZACAO=:hora, '+
                        'PRF_USUARIO=:usuario where PRF_CODIGO=:codigo';
    DM.Query1.ParamByName('descricao').AsString:=Descricao;
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=ApelidoUsuario(Req);
    DM.Query1.ParamByName('codigo').AsInteger:=PRF_CODIGO;
    DM.Query1.ExecSQL;

    Result:=ListaFotos(DM,Empresa,Produto);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(descricaofoto) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
