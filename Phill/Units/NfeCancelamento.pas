//Atualizacoes:
//2026.12.07 - Criada: cancelamento da NF-e na SEFAZ (CancelarNota1Click do FormNfe e o estorno do FormNfeCancelar do Firenet),
//             cancelamento da NF-e denegada (CancelarNotaDenegada1Click) e inutilizacao da NF-e aberta (InutilizarNFe1Click), pela
//             NFe_Util da FlexDocs.
unit NfeCancelamento;

//##############################################################################
// Trocas em relacao ao Firenet:                                              //
// - certificado da base (NomeCertificadoFlexDocs) e XMLs na pasta da empresa //
//   no Phill (PastaNfe), como no NfeEmissao;                                 //
// - o protocolo de cancelamento/inutilizacao e gravado logo depois do        //
//   retorno da SEFAZ, fora da transacao: o que a SEFAZ registrou nao se      //
//   desfaz. O estorno (FormNfeCancelar) roda depois, numa transacao so. Se o //
//   estorno falhar, a nota fica com o protocolo e um novo Cancelar refaz so  //
//   o estorno, sem enviar de novo para a SEFAZ;                              //
// - estoque e pontos pelo MovimentarEstoque/CalcularPontos do NfeFinalizacao //
//   (com Estorno=True), que tem os eventos da TBEstoque/TBPontos do Firenet; //
// - nota denegada: o estorno so roda se a nota foi finalizada (no Firenet    //
//   rodava sempre e dava entrada no estoque de uma nota que nao tinha saido);//
// - inutilizacao: a justificativa e gravada (no Firenet o parametro do SQL   //
//   ficava sem valor); o procInutNFe e o retorno da InutilizaNroNF2G (ou o   //
//   msgRetWS, se vier vazio);                                                //
// - as checagens de matricula (VerificarMatriculaComVenda*, modulo escolar)  //
//   nao foram portadas.                                                      //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Cancelar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function CancelarDenegada(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inutilizar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

implementation
uses System.Classes, System.IOUtils, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Intf, FireDAC.Stan.Option, DataSet.Serialize,
     Main, Funcoes, NFe_Util_2G_TLB, NfeComum, NfeFinalizacao;

const
  PrefixLog='NFE.CANCELAMENTO: ';
  JustificativaMinima=15;
  Linha='====================================================================================';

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

function LerJustificativa(Req: THorseRequest): String;
//JUSTIFICATIVA da tela: sem quebras de linha, ate 120 caracteres (tamanho dos campos de motivo da NFE) e no minimo 15 (SEFAZ).
begin
  Result:=San(Req.ContentFields.Field('JUSTIFICATIVA').AsString,0);
  Result:=Trim(Copy(Trim(Result.Replace(#13#10,' ').Replace(#13,' ').Replace(#10,' ')),1,120));
  if Length(Result)<JustificativaMinima then
  raise Exception.Create('Justificativa inválida: informe no mínimo '+IntToStr(JustificativaMinima)+' caracteres.');
end;

procedure AbrirNfe(DM: TDMFirenet; NFE_CODIGO: Integer);
//a nota, os itens (MasterSource), a empresa e os parametros (o Firenet deixa todos abertos).
begin
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then
  raise Exception.Create('Nenhuma NFe selecionada.');
  DM.TBNfeItens.Close;
  DM.TBNfeItens.Open;
  DM.AbrirEmpresaParametros;
end;

function TemVenda(DM: TDMFirenet): Boolean;
begin
  Result:=(not DM.TBNfeNFE_VENDA.IsNull) and (DM.TBNfeNFE_VENDA.Value<>0);
end;

//###### ESTORNO (FormNfeCancelar) #######

procedure EstornarNfe(DM: TDMFirenet; const Apelido, Motivo: String; Movimentos: Boolean; Log: TStrings);
//FormShow do FormNfeCancelar do Firenet, numa transacao so: estorno do estoque, contas a receber em aberto canceladas (as baixadas vao
//para o log, para estornar a mao), pontos e status C da nota e do pedido de venda. Movimentos=False: so o status (nota denegada que
//nao foi finalizada). Motivo vazio: nao mexe no NFE_MOTIVOCANCELAMENTO.
var
  Transacao: TFDTransaction;
  Q: TFDQuery;
  P: TParametrosFinalizacao;
  NumDocto: String;
begin
  P:=LerParametros(DM);
  NumDocto:='NFE-'+IntToStr(DM.TBNfeNFE_CODIGO.Value);
  Transacao:=TFDTransaction.Create(nil);
  try
    Transacao.Connection:=DM.FDConnection1;
    Transacao.Options.Isolation:=xiReadCommitted;
    UsarTransacao(DM,Transacao);
    Transacao.StartTransaction;
    try
      if Movimentos then
      begin
        MovimentarEstoque(DM,Apelido,Log,Transacao,True);

        if DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value='S' then
        begin
          Log.Add(Linha);
          Log.Add('CANCELANDO CONTAS A RECEBER EM ABERTO...');
          Log.Add(Linha);
          Q:=NovaQuery(DM,Transacao);
          try
            Q.SQL.Text:='select REE_CODIGO, REE_NUMDOCTO from RECEBER where REE_NUMDOCTO like :numdocto and REE_STATUS=''A'' order by REE_CODIGO';
            Q.ParamByName('numdocto').AsString:=NumDocto+'/%';
            Q.Open;
            while not Q.Eof do
            begin
              Log.Add('Cancelando contas a receber numero '+Q.FieldByName('REE_NUMDOCTO').AsString);
              DM.TBReceber.Close;
              DM.TBReceber.ParamByName('codigo').AsInteger:=Q.FieldByName('REE_CODIGO').AsInteger;
              DM.TBReceber.Open;
              DM.TBReceber.Edit;
              DM.TBReceberREE_STATUS.AsString:='C'; //cancelado.
              //BeforePost da TBReceber do Firenet.
              DM.TBReceberREE_DTATUALIZACAO.AsDateTime:=Date;
              DM.TBReceberREE_HRATUALIZACAO.AsDateTime:=Time;
              DM.TBReceberREE_USUARIO.AsString:=Apelido;
              DM.TBReceber.Post;
              Q.Next;
            end;
            Q.Close;
            DM.TBReceber.Close;

            Q.SQL.Text:='select REE_NUMDOCTO from RECEBER where REE_NUMDOCTO like :numdocto and REE_STATUS=''B'' order by REE_CODIGO';
            Q.ParamByName('numdocto').AsString:=NumDocto+'/%';
            Q.Open;
            if not Q.IsEmpty then
            begin
              Log.Add('');
              Log.Add('Os lançamentos abaixo já foram baixados.');
              Log.Add('Verifique e faça os estornos necessários manualmente.');
              while not Q.Eof do
              begin
                Log.Add('Verificar contas a receber numero '+Q.FieldByName('REE_NUMDOCTO').AsString);
                Q.Next;
              end;
            end;
            Q.Close;
            Log.Add('');
          finally
            Q.Free;
          end;
        end else
        Log.Add('SEM MOVIMENTAÇÃO FINANCEIRA...');

        CalcularPontos(DM,P,Apelido,Log,Transacao,True);
      end else
      Log.Add('A NFe não foi finalizada: sem estorno de estoque, financeiro e pontos.');

      //cancela a nota por SQL (como no Firenet) e o pedido de venda, se a nota veio dele.
      Q:=NovaQuery(DM,Transacao);
      try
        if Motivo<>'' then
        Q.SQL.Text:='update NFE set NFE_STATUS=''C'', NFE_MOTIVOCANCELAMENTO=:motivo, NFE_USUARIO=:usuario, NFE_DTATUALIZACAO=:data, '+
                    'NFE_HRATUALIZACAO=:hora where NFE_CODIGO=:codigo and NFE_STATUS<>''C''' else
        Q.SQL.Text:='update NFE set NFE_STATUS=''C'', NFE_USUARIO=:usuario, NFE_DTATUALIZACAO=:data, NFE_HRATUALIZACAO=:hora '+
                    'where NFE_CODIGO=:codigo and NFE_STATUS<>''C''';
        if Motivo<>'' then Q.ParamByName('motivo').AsString:=Motivo;
        Q.ParamByName('usuario').AsString:=Copy(Apelido,1,20);
        Q.ParamByName('data').AsDate:=Date;
        Q.ParamByName('hora').AsTime:=Time;
        Q.ParamByName('codigo').AsInteger:=DM.TBNfeNFE_CODIGO.Value;
        Q.ExecSQL;
        if Q.RowsAffected=0 then
        raise Exception.Create('A NFe já está cancelada (foi alterada por outro usuário).');

        if TemVenda(DM) then
        begin
          Q.SQL.Text:='update VENDAS set VED_STATUS=''C'', VED_USUARIO=:usuario, VED_DTATUALIZACAO=:data, VED_HRATUALIZACAO=:hora '+
                      'where VED_CODIGO=:venda';
          Q.ParamByName('usuario').AsString:=Copy(Apelido,1,20);
          Q.ParamByName('data').AsDate:=Date;
          Q.ParamByName('hora').AsTime:=Time;
          Q.ParamByName('venda').AsInteger:=DM.TBNfeNFE_VENDA.Value;
          Q.ExecSQL;
          Log.Add('Pedido de venda '+DM.TBNfeNFE_VENDA.AsString+' cancelado.');
        end;
      finally
        Q.Free;
      end;

      Transacao.Commit;
    except
      if Transacao.Active then Transacao.Rollback;
      raise;
    end;
  finally
    UsarTransacao(DM,nil);
    Transacao.Free;
  end;
  Log.Add(Linha);
  Log.Add('FIM DO PROCESSO...');
end;

//###### CANCELAMENTO #######

function Cancelar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op cancelar: NFE_CODIGO e JUSTIFICATIVA (minimo 15). CancelarNota1Click do Firenet: evento de cancelamento na SEFAZ (CancelaNFEvento),
//XMLs <chave>-procCancNFe.xml e -pedCancNFe.xml, protocolo e motivo na nota e o estorno do FormNfeCancelar. Se a nota ja tem o
//protocolo de cancelamento (o estorno falhou antes), so refaz o estorno. Devolve {MOTIVO, PROTOCOLO, PROTOCOLODH, LOG, NFE}.
var
  U: NFe_Util_2G_Interface;
  MsgDados, MsgRetWS, MsgResultado, ProtocoloCanc, DHProtocoloCanc: WideString;
  cStat, NFE_CODIGO: Integer;
  Justificativa, Apelido, Pasta, Chave, Certificado: String;
  Log: TStringList;
  Retorno: TJSONObject;
begin
  Log:=TStringList.Create;
  try
    try
      NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(cancelar) '+NFE_CODIGO.ToString+' por '+Apelido);

      AbrirNfe(DM,NFE_CODIGO);
      if DM.TBNfeNFE_STATUS.Value='A' then raise Exception.Create('NFe não finalizada.');
      if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('NFe já cancelada.');
      if DM.TBNfeNFE_STATUS.Value='I' then raise Exception.Create('Esta NFe foi inutilizada.');

      Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
      MsgResultado:='';
      ProtocoloCanc:=Trim(DM.TBNfeNFE_PROTOCOLOCANC.Value);
      DHProtocoloCanc:=DM.TBNfeNFE_PROTOCOLOCANCDH.Value;

      if ProtocoloCanc='' then
      begin
        Justificativa:=LerJustificativa(Req);
        if Trim(DM.TBNfeNFE_PROTOCOLO.Value)='' then raise Exception.Create('Esta NFe não tem o protocolo de autorização.');
        if Chave='' then raise Exception.Create('Esta NFe não tem chave de acesso.');
        Pasta:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value);
        if not ForceDirectories(Pasta) then
        raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFe no servidor.');
        Certificado:=NomeCertificadoFlexDocs(DM);

        MsgDados:='';
        MsgRetWS:='';
        DHProtocoloCanc:='';
        cStat:=0;
        IniciarCOM;
        try
          U:=CoUtil.Create;
          try
            U.CancelaNFEvento(DM.TBParametrosPAR_SIGLAWS.Value,
                              StrToInt(DM.TBParametrosPAR_TIPOAMBIENTE.Value),
                              Certificado,
                              '4.00', //como no Firenet (la a versao do parametro nao e usada aqui).
                              MsgDados,
                              MsgRetWS,
                              cStat,
                              MsgResultado,
                              Chave,
                              Trim(DM.TBNfeNFE_PROTOCOLO.Value),
                              Justificativa,
                              FormatDateTime('yyyy"-"mm"-"dd"  "hh":"nn":"ss',Now), //o mesmo texto do Firenet.
                              ProtocoloCanc,
                              DHProtocoloCanc,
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
        FormMain.Logar(PrefixLog+'(cancelar) '+NFE_CODIGO.ToString+' retorno '+cStat.ToString+' - '+String(MsgResultado));
        if ProtocoloCanc='' then
        raise Exception.Create('O cancelamento não foi registrado pela SEFAZ. '+String(MsgResultado));

        SalvarArquivo(Pasta+Chave+'-procCancNFe.xml',MsgRetWS);
        SalvarArquivo(Pasta+Chave+'-pedCancNFe.xml',MsgDados);

        //protocolo e motivo logo depois do retorno, fora da transacao do estorno: o cancelamento na SEFAZ nao se desfaz.
        DM.Query1.Close;
        DM.Query1.SQL.Text:='update NFE set NFE_PROTOCOLOCANC=:protocolo, NFE_PROTOCOLOCANCDH=:protocolodh, NFE_MOTIVOCANCELAMENTO=:motivo '+
                            'where NFE_CODIGO=:codigo';
        DM.Query1.ParamByName('protocolo').AsString:=ProtocoloCanc;
        DM.Query1.ParamByName('protocolodh').AsString:=DHProtocoloCanc;
        DM.Query1.ParamByName('motivo').AsString:=Justificativa;
        DM.Query1.ParamByName('codigo').AsInteger:=NFE_CODIGO;
        DM.Query1.ExecSQL;

        Log.Add('Cancelamento registrado na SEFAZ: '+String(MsgResultado));
        Log.Add('Protocolo: '+String(ProtocoloCanc)+' - '+String(DHProtocoloCanc));
        Log.Add('');
      end else
      begin
        MsgResultado:='A NFe já tinha o protocolo de cancelamento: só o estorno foi refeito.';
        Log.Add('A NFe já tem o protocolo de cancelamento '+String(ProtocoloCanc)+': refazendo só o estorno.');
        Log.Add('');
      end;

      try
        EstornarNfe(DM,Apelido,'',True,Log);
      except on ex:Exception do
        raise Exception.Create('A NFe foi cancelada na SEFAZ (protocolo '+String(ProtocoloCanc)+'), mas o estorno não foi gravado: '+
                               ex.Message+#13#10#13#10+'Corrija e use Cancelar NF-e de novo: só o estorno será refeito.');
      end;
      FormMain.Logar(PrefixLog+'(cancelar) '+NFE_CODIGO.ToString+' cancelada.');

      DM.TBNfe.Close;
      DM.TBNfe.Open;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('MOTIVO',String(MsgResultado));
      Retorno.AddPair('PROTOCOLO',String(ProtocoloCanc));
      Retorno.AddPair('PROTOCOLODH',String(DHProtocoloCanc));
      Retorno.AddPair('LOG',Log.Text);
      Retorno.AddPair('NFE',DM.TBNfe.ToJSONObject);
      Result:=RetornoOK(Retorno);

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(cancelar) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Log.Free;
  end;
end;

function CancelarDenegada(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op cancelardenegada: NFE_CODIGO. CancelarNotaDenegada1Click do Firenet: confere na SEFAZ (ConsultaNF2G) se a nota foi denegada (110)
//e cancela no sistema (status C, motivo NFE DENEGADA, pedido de venda cancelado). O estorno do FormNfeCancelar so roda se a nota foi
//finalizada. Devolve {MOTIVO, LOG, NFE}.
var
  U: NFe_Util_2G_Interface;
  DadosMsg, RetWS, MsgResultado: WideString;
  I, NFE_CODIGO: Integer;
  Apelido, Certificado: String;
  Log: TStringList;
  Retorno: TJSONObject;
begin
  Log:=TStringList.Create;
  try
    try
      NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(cancelardenegada) '+NFE_CODIGO.ToString+' por '+Apelido);

      AbrirNfe(DM,NFE_CODIGO);
      if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('NFe já cancelada.');
      if DM.TBNfeNFE_STATUS.Value='I' then raise Exception.Create('Esta NFe foi inutilizada.');
      if Trim(DM.TBNfeNFE_CHAVEACESSO.Value)='' then raise Exception.Create('Esta NFe não tem chave de acesso.');
      Certificado:=NomeCertificadoFlexDocs(DM);

      DadosMsg:='';
      RetWS:='';
      MsgResultado:='';
      IniciarCOM;
      try
        U:=CoUtil.Create;
        try
          I:=U.ConsultaNF2G(DM.TBParametrosPAR_SIGLAWS.Value,
                            StrToInt(DM.TBParametrosPAR_TIPOAMBIENTE.Value),
                            Certificado,
                            DM.TBParametrosPAR_VERSAOXML.Value,
                            DadosMsg,
                            RetWS,
                            MsgResultado,
                            Trim(DM.TBNfeNFE_CHAVEACESSO.Value),
                            ProxyNFe(DM),
                            DM.TBParametrosPAR_PROXYUSER.Value,
                            DM.TBParametrosPAR_PROXYPASSWORD.Value);
        finally
          U:=nil;
        end;
      finally
        FinalizarCOM;
      end;
      FormMain.Logar(PrefixLog+'(cancelardenegada) '+NFE_CODIGO.ToString+' consulta '+I.ToString+' - '+String(MsgResultado));
      if I<>110 then
      raise Exception.Create('Esta NFe não foi denegada pela SEFAZ.'+#13#10#13#10+String(MsgResultado));

      Log.Add('Cancelamento de NFe denegada...');
      Log.Add(String(MsgResultado));
      Log.Add('');
      EstornarNfe(DM,Apelido,'NFE DENEGADA',DM.TBNfeNFE_STATUS.Value='F',Log);
      FormMain.Logar(PrefixLog+'(cancelardenegada) '+NFE_CODIGO.ToString+' cancelada.');

      DM.TBNfe.Close;
      DM.TBNfe.Open;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('MOTIVO',String(MsgResultado));
      Retorno.AddPair('LOG',Log.Text);
      Retorno.AddPair('NFE',DM.TBNfe.ToJSONObject);
      Result:=RetornoOK(Retorno);

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(cancelardenegada) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Log.Free;
  end;
end;

//###### INUTILIZACAO #######

function Inutilizar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op inutilizar: NFE_CODIGO e JUSTIFICATIVA (minimo 15). InutilizarNFe1Click do Firenet: inutiliza na SEFAZ o numero da nota aberta
//(InutilizaNroNF2G), grava o <chave>-procInutNFe.xml, o protocolo, o motivo e o status I e, se a nota veio de um pedido de venda,
//sincroniza o pedido (SincronizarPedidoDeVenda) e muda o status dele para I. Devolve {MOTIVO, PROTOCOLO, PROTOCOLODH, LOG, NFE}.
var
  U: NFe_Util_2G_Interface;
  MsgDados, MsgRetWS, MsgResultado, ProtocoloInut, DHProtocoloInut, ProcInut: WideString;
  cStat, NFE_CODIGO: Integer;
  Justificativa, Apelido, Pasta, Chave, Certificado: String;
  Log: TStringList;
  Transacao: TFDTransaction;
  Q: TFDQuery;
  Retorno: TJSONObject;
begin
  Log:=TStringList.Create;
  try
    try
      NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(inutilizar) '+NFE_CODIGO.ToString+' por '+Apelido);

      AbrirNfe(DM,NFE_CODIGO);
      Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
      if Trim(DM.TBNfeNFE_PROTOCOLO.Value)<>'' then
      raise Exception.Create('NFe já autorizada para uso. Proceda com o cancelamento da NFe.');
      if Chave='' then
      raise Exception.Create('Esta NFe não possui chave de acesso. Use Recriar chave de acesso.');
      if Trim(DM.TBNfeNFE_PROTOCOLOINUT.Value)<>'' then
      raise Exception.Create('NFe já inutilizada.');
      if DM.TBNfeNFE_STATUS.Value<>'A' then
      raise Exception.Create('Somente NFe em aberto podem ser inutilizadas.');
      Justificativa:=LerJustificativa(Req);

      Pasta:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value);
      if not ForceDirectories(Pasta) then
      raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFe no servidor.');
      Certificado:=NomeCertificadoFlexDocs(DM);

      MsgDados:='';
      MsgRetWS:='';
      MsgResultado:='';
      ProtocoloInut:='';
      DHProtocoloInut:='';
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
                                       FormatDateTime('yy',DM.TBNfeNFE_DTEMISSAO.Value), //ano da emissao com 2 digitos.
                                       Digitos(DM.TBEmpresaEMP_CNPJ.Value),
                                       IntToStr(DM.TBNfeNFE_MODELO.Value),
                                       IntToStr(DM.TBNfeNFE_SERIE.Value),
                                       IntToStr(DM.TBNfeNFE_CODIGO.Value),
                                       IntToStr(DM.TBNfeNFE_CODIGO.Value),
                                       Justificativa,
                                       ProtocoloInut,
                                       DHProtocoloInut,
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
      FormMain.Logar(PrefixLog+'(inutilizar) '+NFE_CODIGO.ToString+' retorno '+cStat.ToString+' - '+String(MsgResultado));
      if ProtocoloInut='' then
      raise Exception.Create('A inutilização não foi registrada pela SEFAZ. '+String(MsgResultado));

      if ProcInut<>'' then
      SalvarArquivo(Pasta+Chave+'-procInutNFe.xml',ProcInut) else
      SalvarArquivo(Pasta+Chave+'-procInutNFe.xml',MsgRetWS);

      //protocolo, motivo e status logo depois do retorno: a inutilizacao na SEFAZ nao se desfaz.
      DM.Query1.Close;
      DM.Query1.SQL.Text:='update NFE set NFE_PROTOCOLOINUT=:protocolo, NFE_PROTOCOLOINUTDH=:protocolodh, NFE_MOTIVOINUTILIZACAO=:motivo, '+
                          'NFE_STATUS=''I'', NFE_USUARIO=:usuario, NFE_DTATUALIZACAO=:data, NFE_HRATUALIZACAO=:hora where NFE_CODIGO=:codigo';
      DM.Query1.ParamByName('protocolo').AsString:=ProtocoloInut;
      DM.Query1.ParamByName('protocolodh').AsString:=DHProtocoloInut;
      DM.Query1.ParamByName('motivo').AsString:=Justificativa;
      DM.Query1.ParamByName('usuario').AsString:=Copy(Apelido,1,20);
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('codigo').AsInteger:=NFE_CODIGO;
      DM.Query1.ExecSQL;
      Log.Add('Inutilização registrada na SEFAZ: '+String(MsgResultado));
      Log.Add('Protocolo: '+String(ProtocoloInut)+' - '+String(DHProtocoloInut));

      //o pedido de venda fica igual a NFe e inutilizado, como no Firenet.
      if TemVenda(DM) then
      begin
        Transacao:=TFDTransaction.Create(nil);
        try
          Transacao.Connection:=DM.FDConnection1;
          Transacao.Options.Isolation:=xiReadCommitted;
          Transacao.StartTransaction;
          try
            Log.Add('');
            SincronizarPedidoDeVenda(DM,Log,Transacao);
            Q:=NovaQuery(DM,Transacao);
            try
              Q.SQL.Text:='update VENDAS set VED_STATUS=''I'', VED_USUARIO=:usuario, VED_DTATUALIZACAO=:data, VED_HRATUALIZACAO=:hora '+
                          'where VED_CODIGO=:venda';
              Q.ParamByName('usuario').AsString:=Copy(Apelido,1,20);
              Q.ParamByName('data').AsDate:=Date;
              Q.ParamByName('hora').AsTime:=Time;
              Q.ParamByName('venda').AsInteger:=DM.TBNfeNFE_VENDA.Value;
              Q.ExecSQL;
            finally
              Q.Free;
            end;
            Transacao.Commit;
            Log.Add('Pedido de venda '+DM.TBNfeNFE_VENDA.AsString+' inutilizado.');
          except on ex:Exception do
            begin
              if Transacao.Active then Transacao.Rollback;
              raise Exception.Create('A NFe foi inutilizada na SEFAZ (protocolo '+String(ProtocoloInut)+'), mas o pedido de venda '+
                                     DM.TBNfeNFE_VENDA.AsString+' não foi atualizado: '+ex.Message);
            end;
          end;
        finally
          Transacao.Free;
        end;
      end;
      FormMain.Logar(PrefixLog+'(inutilizar) '+NFE_CODIGO.ToString+' inutilizada.');

      DM.TBNfe.Close;
      DM.TBNfe.Open;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('MOTIVO',String(MsgResultado));
      Retorno.AddPair('PROTOCOLO',String(ProtocoloInut));
      Retorno.AddPair('PROTOCOLODH',String(DHProtocoloInut));
      Retorno.AddPair('LOG',Log.Text);
      Retorno.AddPair('NFE',DM.TBNfe.ToJSONObject);
      Result:=RetornoOK(Retorno);

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(inutilizar) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Log.Free;
  end;
end;

end.
