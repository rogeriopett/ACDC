//Atualizacoes:
//2026.11.30 - Criada: certificado digital da empresa enviado pelo Angus (visualizar, enviar e remover), guardado na tabela CERTIFICADOS da base dela.
unit Firenet.Certificado;

interface

uses Horse, System.JSON, System.SysUtils, System.Classes, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Enviar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Remover(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

function Digitos(const Texto: String): String;
function Erro(const Msg: String): TJSONObject;

const
  PrefixLog='FIRENET.CERTIFICADO: ';
  TamanhoMaximo=1024*1024; //um .pfx tem poucos KB; 1 MB e folga.

implementation
uses Acessos, Funcoes, Certificados, Data.DB, ACBrNFe;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/certificado', VerificarOperacao);
  //controle de acessos (Acessos.pas). Todas as ops sao controladas.
  RegistrarFuncao('firenet/certificado','visualizar','Certificado Digital','Visualizar');
  RegistrarFuncao('firenet/certificado','enviar',    'Certificado Digital','Enviar certificado');
  RegistrarFuncao('firenet/certificado','remover',   'Certificado Digital','Remover certificado');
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

      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='enviar'     then Res.Send( Enviar(DM,Req)     ).Status(200) else
      if Operacao='remover'    then Res.Send( Remover(DM,Req)    ).Status(200) else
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

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//so os dados para a tela: o arquivo e a senha nunca saem do servidor.
var
  Retorno, Dados: TJSONObject;
begin
  try
    FormMain.Logar(PrefixLog+'(visualizar)');

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    if not TabelaCertificadosExiste(DM) then
    begin
      Dados:=TJSONObject.Create;
      Dados.AddPair('TABELA','N');
      Dados.AddPair('EXISTE','N');
    end else
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add(
        'select CER_ARQUIVONOME, CER_TITULAR, CER_CNPJ, CER_NUMEROSERIE, CER_CERTIFICADORA, CER_DTVALIDADE, '+
        'CER_DTCADASTRO, CER_HRCADASTRO, CER_USUARIO from CERTIFICADOS where CER_CODIGO=1');
      DM.Query1.Open;
      if DM.Query1.IsEmpty then
      begin
        Dados:=TJSONObject.Create;
        Dados.AddPair('EXISTE','N');
      end else
      begin
        Dados:=DM.Query1.ToJSONObject;
        Dados.AddPair('EXISTE','S');
        //dias ate o vencimento (negativo se ja venceu).
        Dados.AddPair('DIAS',TJSONNumber.Create(Trunc(DM.Query1.FieldByName('CER_DTVALIDADE').AsDateTime)-Trunc(Date)));
      end;
      DM.Query1.Close;
      Dados.AddPair('TABELA','S');
    end;
    Dados.AddPair('EMP_CNPJ',DM.TBEmpresaEMP_CNPJ.Value);
    Dados.AddPair('EMP_NOME',DM.TBEmpresaEMP_NOME.Value);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Dados);
    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Enviar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//recebe o .pfx e a senha; so grava se o certificado abrir com a senha, estiver no prazo
//e for da propria empresa (raiz do CNPJ, ou o CPF inteiro).
var
  Usuario: TJSONObject;
  NFe: TACBrNFe;
  Stream: TStream;
  Dados: AnsiString;
  Senha, NomeArquivo, DocCertificado, DocEmpresa: String;
  Validade: TDateTime;
begin
  Usuario:=nil;
  NFe:=nil;
  try
    try
      if not TabelaCertificadosExiste(DM) then
      raise Exception.Create('A base desta empresa ainda não tem a tabela de certificados. Atualize o Firenet (versão 408 da base).');

      if (Req.RawWebRequest.Files.Count<=0) or (Req.RawWebRequest.Files.Items[0].Stream.Size<=0) then
      raise Exception.Create('Selecione o arquivo do certificado (.pfx).');

      NomeArquivo:=ExtractFileName(Req.RawWebRequest.Files[0].FileName);
      if not (LowerCase(ExtractFileExt(NomeArquivo))='.pfx') and not (LowerCase(ExtractFileExt(NomeArquivo))='.p12') then
      raise Exception.Create('O certificado deve ser um arquivo .pfx (ou .p12).');

      Stream:=Req.RawWebRequest.Files[0].Stream;
      if Stream.Size>TamanhoMaximo then
      raise Exception.Create('Arquivo muito grande para um certificado digital.');

      //a senha nao passa pelo San: pode ter qualquer caractere.
      Senha:=Req.ContentFields.Field('SENHA').AsString;
      if Senha='' then
      raise Exception.Create('Informe a senha do certificado.');
      if Length(Senha)>40 then
      raise Exception.Create('A senha do certificado pode ter no máximo 40 caracteres.');

      Usuario:=GetUserFromToken(Req);

      FormMain.Logar(PrefixLog+'(enviar) '+NomeArquivo);

      SetLength(Dados,Stream.Size);
      Stream.Position:=0;
      Stream.ReadBuffer(Dados[1],Stream.Size);

      //abre o certificado pela memoria, como sera usado depois.
      NFe:=TACBrNFe.Create(nil);
      ConfigurarSSL(NFe);
      NFe.Configuracoes.Certificados.DadosPFX:=Dados;
      NFe.Configuracoes.Certificados.Senha:=AnsiString(Senha);
      try
        NFe.SSL.CarregarCertificado;
      except on ex:Exception do
        raise Exception.Create('Não foi possível abrir o certificado. Confira o arquivo e a senha. ('+ex.Message+')');
      end;

      Validade:=NFe.SSL.CertDataVenc;
      if Validade<Now then
      raise Exception.Create('Este certificado venceu em '+FormatDateTime('dd/mm/yyyy',Validade)+'.');

      //o certificado precisa ser da empresa: mesma raiz de CNPJ (matriz e filiais), ou o mesmo CPF.
      DM.TBEmpresa.Close;
      DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
      DM.TBEmpresa.Open;
      DocEmpresa:=Digitos(DM.TBEmpresaEMP_CNPJ.Value);
      DocCertificado:=Digitos(NFe.SSL.CertCNPJ);
      if DocCertificado='' then
      raise Exception.Create('Não foi possível ler o CNPJ do certificado.');
      if (Length(DocEmpresa)=14) and (Length(DocCertificado)=14) then
      begin
        if Copy(DocEmpresa,1,8)<>Copy(DocCertificado,1,8) then
        raise Exception.Create('Este certificado é do CNPJ '+DocCertificado+', que não pertence a esta empresa ('+DocEmpresa+').');
      end else
      if DocEmpresa<>DocCertificado then
      raise Exception.Create('Este certificado é do documento '+DocCertificado+', que não é o desta empresa ('+DocEmpresa+').');

      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add(
        'update or insert into CERTIFICADOS (CER_CODIGO, CER_ARQUIVO, CER_ARQUIVONOME, CER_SENHA, CER_TITULAR, CER_CNPJ, '+
        'CER_NUMEROSERIE, CER_CERTIFICADORA, CER_DTVALIDADE, CER_DTCADASTRO, CER_HRCADASTRO, CER_USUARIO) '+
        'values (1, :arquivo, :nome, :senha, :titular, :cnpj, :serie, :certificadora, :validade, :data, :hora, :usuario) '+
        'matching (CER_CODIGO)');
      Stream.Position:=0;
      DM.Query1.ParamByName('arquivo').LoadFromStream(Stream,ftBlob);
      DM.Query1.ParamByName('nome').AsString:=Copy(NomeArquivo,1,80);
      DM.Query1.ParamByName('senha').AsString:=Senha; //texto puro (DN_PASSWORD).
      DM.Query1.ParamByName('titular').AsString:=Copy(NFe.SSL.CertRazaoSocial,1,300);
      DM.Query1.ParamByName('cnpj').AsString:=DocCertificado;
      DM.Query1.ParamByName('serie').AsString:=Copy(NFe.SSL.CertNumeroSerie,1,50);
      DM.Query1.ParamByName('certificadora').AsString:=Copy(NFe.SSL.CertCertificadora,1,300);
      DM.Query1.ParamByName('validade').AsDate:=Validade;
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('usuario').AsString:=Usuario.GetValue<String>('USU_APELIDO');
      DM.Query1.ExecSQL;

      Result:=Visualizar(DM,Req);
    finally
      FreeAndNil(NFe);
      FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(enviar) exception: '+ex.Message);
      Result:=Erro(ex.Message);
    end;
  end;
end;

function Remover(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
begin
  try
    FormMain.Logar(PrefixLog+'(remover)');

    if not TabelaCertificadosExiste(DM) then
    raise Exception.Create('A base desta empresa ainda não tem a tabela de certificados. Atualize o Firenet (versão 408 da base).');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('delete from CERTIFICADOS where CER_CODIGO=1');
    DM.Query1.ExecSQL;

    Result:=Visualizar(DM,Req);

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Digitos(const Texto: String): String;
var C: Char;
begin
  Result:='';
  for C in Texto do
    if CharInSet(C,['0'..'9']) then Result:=Result+C;
end;

function Erro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
