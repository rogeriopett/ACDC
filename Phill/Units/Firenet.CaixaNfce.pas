//Atualizacoes:
//2026.12.11 - Criada: frente de caixa da NFC-e no Angus (rota firenet/caixa), port do FormNfceCaixa, FormNfcePagamento,
//             FormNfceAlterarDesconto e FormNfceAlterarAcrescimo do Firenet. O cupom em andamento fica no servidor (NFC-e em aberto),
//             a emissao e pelo NfceEmissor (ACBr agora) e, sem resposta da SEFAZ, entra em contingencia off-line sozinha e avisa.
//             (O Firenet.Caixa e o fluxo de caixa: rota firenet/caixa. Esta e a rota firenet/caixanfce.)
unit Firenet.CaixaNfce;

//##############################################################################
// Fluxo: status (cupom aberto do usuario) -> item/cliente/vendedor/dav ->    //
// desconto/acrescimo -> finalizar (pagamentos + emissao) -> danfce.          //
// Regras do Firenet mantidas:                                                //
// - cupom novo com cliente 1 (consumidor final), CFOP e condicao padrao;     //
// - reaproveita o numero de um cupom cancelado antes do envio (status I,    //
//   sem pedido e sem inutilizacao) se ele nao existe na SEFAZ (cStat 217);   //
// - item: aliquotas do produto ou do estado (PRO_ICMSALIQUOTAPOR='E'),       //
//   comissao do vendedor (PAR_COMISSAOPOR='V'), preco pela tabela do cliente,//
//   reforma tributaria pela regra fiscal do produto e, em homologacao, o     //
//   primeiro item com a descricao "SEM VALOR FISCAL";                        //
// - finalizar: autorizada = protocolo, QR Code, estoque, contas a receber,   //
//   status F; sem resposta da SEFAZ = o cupom fica pendente de consulta (P), //
//   liga a contingencia e emite uma copia com numero novo off-line (S);      //
//   duplicidade (204) = pendente de consulta.                                //
// Decisoes do usuario / diferencas de proposito:                             //
// - cupom cancelado antes do envio que veio de DAV: o pedido volta para      //
//   aberto (VED_STATUS='A', VED_DAV='N') e o cupom fica para inutilizar (o   //
//   numero nao e reaproveitado, porque tem NFC_VENDA);                       //
// - o reaproveitamento tem trava (update com NFC_STATUS='I' no where) e      //
//   refaz data, tipo de emissao e chave de acesso;                           //
// - o tipo de emissao da nota acompanha o parametro na hora de finalizar     //
//   (e a chave e refeita), para a chave sempre bater com o tpEmis do XML;    //
// - identificar cliente copia tambem UF, CEP, fone e IE (o Firenet ficava    //
//   com os do consumidor final);                                             //
// - acrescimo: a diferenca do arredondamento vai para o primeiro item com o  //
//   sinal certo (o Firenet sempre somava);                                   //
// - o preco do item sem tabela no cliente e o PRO_PRECOVENDA.               //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, System.Classes, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Status(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function IncluirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function CancelarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function IdentificarCliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function IdentificarVendedor(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ListarDavs(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function CarregarDav(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function CancelarCupom(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Pagamentos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Desconto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Acrescimo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Finalizar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Contingencia(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function StatusServico(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

const
  PrefixLog='FIRENET.CAIXANFCE: ';
  JustificativaContingencia='EMISSAO EM CONTINGENCIA OFFLINE';

implementation
uses System.StrUtils, Acessos, Funcoes, FuncoesFirenet, Data.DB, FireDAC.Comp.Client, Firenet.Nfces, NfceComum, NfceEmissor,
     NfceFinalizacao, NfceImpressao;

//auxiliares (no fim da unit).
function NovaQ(DM: TDMFirenet): TFDQuery; forward;
procedure Auditoria(DM: TDMFirenet; const Apelido: String); forward;
procedure AbrirCupom(DM: TDMFirenet; NFC_CODIGO: Integer); forward;
function Cupom(DM: TDMFirenet; NFC_CODIGO: Integer; Extra: TJSONObject = nil): TJSONObject; forward;
function IniciarVenda(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): Integer; forward;
function Online(DM: TDMFirenet): Boolean; forward;
procedure SincronizarTipoEmissao(DM: TDMFirenet; const Apelido: String); forward;
procedure EntrarEmContingencia(DM: TDMFirenet; NFC_CODIGO: Integer; const Apelido: String); forward;
function DuplicarNfce(DM: TDMFirenet; const Apelido: String): Integer; forward;


procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/caixanfce', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: status, pagamentos e davs.
  RegistrarFuncao('firenet/caixanfce','item',          'Caixa NFC-e','Incluir item');
  RegistrarFuncao('firenet/caixanfce','cancelaritem',  'Caixa NFC-e','Cancelar item');
  RegistrarFuncao('firenet/caixanfce','cliente',       'Caixa NFC-e','Identificar cliente');
  RegistrarFuncao('firenet/caixanfce','vendedor',      'Caixa NFC-e','Identificar vendedor');
  RegistrarFuncao('firenet/caixanfce','dav',           'Caixa NFC-e','Carregar DAV');
  RegistrarFuncao('firenet/caixanfce','cancelarcupom', 'Caixa NFC-e','Cancelar o cupom em andamento');
  RegistrarFuncao('firenet/caixanfce','desconto',      'Caixa NFC-e','Desconto');
  RegistrarFuncao('firenet/caixanfce','acrescimo',     'Caixa NFC-e','Acréscimo');
  RegistrarFuncao('firenet/caixanfce','finalizar',     'Caixa NFC-e','Finalizar a venda (emitir a NFC-e)');
  RegistrarFuncao('firenet/caixanfce','danfce',        'Caixa NFC-e','Imprimir DANFCE');
  RegistrarFuncao('firenet/caixanfce','contingencia',  'Caixa NFC-e','Ligar/desligar a contingência off-line');
  RegistrarFuncao('firenet/caixanfce','statusservico', 'Caixa NFC-e','Consultar o status do serviço na SEFAZ');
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
      DM.AbrirEmpresaParametros;

      if Operacao='status'        then Res.Send( Status(DM,Req)                  ).Status(200) else
      if Operacao='item'          then Res.Send( IncluirItem(DM,Req)             ).Status(200) else
      if Operacao='cancelaritem'  then Res.Send( CancelarItem(DM,Req)            ).Status(200) else
      if Operacao='cliente'       then Res.Send( IdentificarCliente(DM,Req)      ).Status(200) else
      if Operacao='vendedor'      then Res.Send( IdentificarVendedor(DM,Req)     ).Status(200) else
      if Operacao='davs'          then Res.Send( ListarDavs(DM,Req)              ).Status(200) else
      if Operacao='dav'           then Res.Send( CarregarDav(DM,Req)             ).Status(200) else
      if Operacao='cancelarcupom' then Res.Send( CancelarCupom(DM,Req)           ).Status(200) else
      if Operacao='pagamentos'    then Res.Send( Pagamentos(DM,Req)              ).Status(200) else
      if Operacao='desconto'      then Res.Send( Desconto(DM,Req)                ).Status(200) else
      if Operacao='acrescimo'     then Res.Send( Acrescimo(DM,Req)               ).Status(200) else
      if Operacao='finalizar'     then Res.Send( Finalizar(DM,Req,Empresa)       ).Status(200) else
      if Operacao='danfce'        then Res.Send( NfceImpressao.Danfce(DM,Req)    ).Status(200) else
      if Operacao='contingencia'  then Res.Send( Contingencia(DM,Req)            ).Status(200) else
      if Operacao='statusservico' then Res.Send( StatusServico(DM,Req,Empresa)   ).Status(200) else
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

function Status(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//abertura do caixa: parametros (ambiente, contingencia, impressao), o vendedor do usuario, o cupom em aberto do usuario (para continuar
//depois de recarregar a pagina) e quantas NFC-e estao pendentes (emitidas off-line ou pendentes de consulta), como o FormShow do Firenet.
var
  Retorno, Parametros: TJSONObject;
  Q: TFDQuery;
  Vendedor: Integer;
  NomeVendedor: String;
begin
  Q:=NovaQ(DM);
  try
    try
      Retorno:=TJSONObject.Create;
      Parametros:=TJSONObject.Create;
      Parametros.AddPair('PAR_TIPOAMBIENTENFCE',Trim(DM.TBParametrosPAR_TIPOAMBIENTENFCE.Value));
      Parametros.AddPair('PAR_NFCETIPOEMISSAO',DM.TBParametrosPAR_NFCETIPOEMISSAO.Value);
      if DM.TBParametrosPAR_NFCECONTINGENCIADATA.IsNull then
      Parametros.AddPair('PAR_NFCECONTINGENCIADATA','') else
      Parametros.AddPair('PAR_NFCECONTINGENCIADATA',FormatDateTime('yyyy"-"mm"-"dd',DM.TBParametrosPAR_NFCECONTINGENCIADATA.Value));
      Parametros.AddPair('PAR_NFCECONTINGENCIAHORA',DM.TBParametrosPAR_NFCECONTINGENCIAHORA.AsString);
      Parametros.AddPair('PAR_NFCECONTINGENCIAJUST',DM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value);
      Parametros.AddPair('PAR_NFCEIMPRIMIR',DM.TBParametrosPAR_NFCEIMPRIMIR.AsString);
      Parametros.AddPair('PAR_NFCETEMPOMSG',TJSONNumber.Create(DM.TBParametrosPAR_NFCETEMPOMSG.Value));
      Parametros.AddPair('PAR_REFORMATRIBUTARIA',DM.TBParametrosPAR_REFORMATRIBUTARIA.AsString);
      Parametros.AddPair('ONLINE',IfThen(Online(DM),'S','N'));
      Retorno.AddPair('PARAMETROS',Parametros);

      Vendedor:=VendedorUsuario(DM,Req,NomeVendedor);
      Retorno.AddPair('VEN_CODIGO',TJSONNumber.Create(Vendedor));
      Retorno.AddPair('VEN_NOME',NomeVendedor);

      Q.SQL.Text:='select count(*) from NFCE where NFC_STATUS=''A'' and NFC_CONTINGENCIA in (''S'',''P'')';
      Q.Open;
      Retorno.AddPair('PENDENTES',TJSONNumber.Create(Q.Fields[0].AsInteger));
      Q.Close;

      Q.SQL.Text:='select first(1) NFC_CODIGO from NFCE where NFC_STATUS=''A'' and NFC_CONTINGENCIA=''N'' and '+
                  '(NFC_PROTOCOLO is null or NFC_PROTOCOLO='''') and NFC_USUARIO=:usuario order by NFC_CODIGO desc';
      Q.ParamByName('usuario').AsString:=Copy(ApelidoUsuario(Req),1,DM.TBNfceNFC_USUARIO.Size);
      Q.Open;
      if Q.IsEmpty then
      Retorno.AddPair('CUPOM',TJSONNull.Create) else
      begin
        AbrirNfce(DM,Q.Fields[0].AsInteger);
        Retorno.AddPair('CUPOM',RegistroNfce(DM));
      end;
      Q.Close;
      Result:=RetornoOK(Retorno);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(status) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
  end;
end;

function IncluirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//EditCodigoKeyPress + IncluirItem do FormNfceCaixa: CODIGO (codigo do produto ou codigo de barras), QUANTIDADE e NFC_CODIGO (0 = comeca
//uma venda). Devolve o cupom.
var
  NFC_CODIGO, Produto: Integer;
  Codigo, Tabela, Apelido: String;
  Quantidade: Extended;
  Q: TFDQuery;
  PorCodigo: Boolean;
begin
  Q:=NovaQ(DM);
  try
    try
      NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
      Codigo:=Trim(Req.ContentFields.Field('CODIGO').AsString);
      Quantidade:=Req.ContentFields.Field('QUANTIDADE').AsFloat;
      if Quantidade<=0 then Quantidade:=1;
      Apelido:=ApelidoUsuario(Req);
      if Codigo='' then
      raise Exception.Create('Informe o código ou o código de barras do produto.');

      //localiza o produto pelo codigo de barras ou pelo codigo (o codigo de barras tem preferencia).
      PorCodigo:=(Length(SoDigitos(Codigo))=Length(Codigo)) and (Length(Codigo)<=9);
      if PorCodigo then
      Q.SQL.Text:='select first(1) PRO_CODIGO from PRODUTOS where PRO_CODIGOBARRAS=:barras or PRO_CODIGO=:codigo '+
                  'order by iif(PRO_CODIGOBARRAS=:barras2,0,1)' else
      Q.SQL.Text:='select first(1) PRO_CODIGO from PRODUTOS where PRO_CODIGOBARRAS=:barras';
      Q.ParamByName('barras').AsString:=Codigo;
      if PorCodigo then
      begin
        Q.ParamByName('barras2').AsString:=Codigo;
        Q.ParamByName('codigo').AsInteger:=StrToInt(Codigo);
      end;
      Q.Open;
      if Q.IsEmpty then
      raise Exception.Create('Produto não localizado: '+Codigo);
      Produto:=Q.Fields[0].AsInteger;
      Q.Close;

      DM.TBProdutos.Close;
      DM.TBProdutos.ParamByName('codigo').AsInteger:=Produto;
      DM.TBProdutos.Open;
      if DM.TBProdutosPRO_CFOP.IsNull or (DM.TBProdutosPRO_CFOP.Value=0) then
      raise Exception.Create('Produto sem CFOP cadastrada: '+DM.TBProdutosPRO_NOME.Value);
      if Trim(DM.TBProdutosPRO_TRIBUTO.AsString)='' then
      raise Exception.Create('Produto sem tributo cadastrado: '+DM.TBProdutosPRO_NOME.Value);

      if NFC_CODIGO=0 then NFC_CODIGO:=IniciarVenda(DM,Req,'');
      AbrirCupom(DM,NFC_CODIGO);

      DM.TBClientes.Close;
      DM.TBClientes.ParamByName('codigo').AsInteger:=DM.TBNfceNFC_CLIENTE.Value;
      DM.TBClientes.Open;
      DM.TBVendedores.Close;
      DM.TBVendedores.ParamByName('codigo').AsInteger:=DM.TBNfceNFC_VENDEDOR.Value;
      DM.TBVendedores.Open;
      DM.TBAliquotas.Close;
      DM.TBAliquotas.ParamByName('codigo').AsString:=DM.TBNfceNFC_ESTADO.Value;
      DM.TBAliquotas.Open;
      DM.TBRegrasFiscais.Close;
      DM.TBRegrasFiscais.ParamByName('codigo').AsInteger:=DM.TBProdutosPRO_REGRAFISCAL.Value;
      DM.TBRegrasFiscais.Open;

      AbrirItensNfce(DM);
      DM.TBNfceItens.Insert; //TBNfceItensAfterInsert: padroes, nota e sequencia.
      DM.TBNfceItensNCI_ALIQCOFINS.AsExtended:=DM.TBProdutosPRO_ALIQCOFINS.AsExtended;
      DM.TBNfceItensNCI_ALIQCOFINSST.AsExtended:=DM.TBProdutosPRO_ALIQCOFINSST.AsExtended;
      DM.TBNfceItensNCI_ALIQFCP.AsExtended:=DM.TBAliquotasALI_ALIQFCP.AsExtended;
      DM.TBNfceItensNCI_ALIQFCPST.AsExtended:=DM.TBAliquotasALI_ALIQFCPST.AsExtended;
      if DM.TBProdutosPRO_ICMSALIQUOTAPOR.Value='E' then
      begin
        DM.TBNfceItensNCI_ALIQICMS.AsExtended:=DM.TBAliquotasALI_ALIQUOTA.AsExtended;
        DM.TBNfceItensNCI_ALIQICMSADICST.AsExtended:=DM.TBAliquotasALI_ALIQICMSADICST.AsExtended;
        DM.TBNfceItensNCI_ALIQICMSRED.AsExtended:=DM.TBAliquotasALI_ALIQICMSRED.AsExtended;
        DM.TBNfceItensNCI_ALIQICMSST.AsExtended:=DM.TBAliquotasALI_ALIQICMSST.AsExtended;
      end else
      begin
        DM.TBNfceItensNCI_ALIQICMS.AsExtended:=DM.TBProdutosPRO_ALIQICMS.AsExtended;
        DM.TBNfceItensNCI_ALIQICMSADICST.AsExtended:=DM.TBProdutosPRO_ALIQICMSADICST.AsExtended;
        DM.TBNfceItensNCI_ALIQICMSRED.AsExtended:=DM.TBProdutosPRO_ALIQICMSRED.AsExtended;
        DM.TBNfceItensNCI_ALIQICMSST.AsExtended:=DM.TBProdutosPRO_ALIQICMSST.AsExtended;
      end;
      DM.TBNfceItensNCI_ALIQICMSINTER.AsExtended:=DM.TBAliquotasALI_ALIQICMSINTER.AsExtended;
      DM.TBNfceItensNCI_ALIQICMSINTERPART.AsExtended:=DM.TBAliquotasALI_ALIQICMSINTERPART.AsExtended;
      DM.TBNfceItensNCI_ALIQIPI.AsExtended:=DM.TBProdutosPRO_ALIQIPI.AsExtended;
      DM.TBNfceItensNCI_ALIQPIS.AsExtended:=DM.TBProdutosPRO_ALIQPIS.AsExtended;
      DM.TBNfceItensNCI_ALIQPISST.AsExtended:=DM.TBProdutosPRO_ALIQPISST.AsExtended;
      DM.TBNfceItensNCI_ALMOXARIFADO.Value:=DM.TBParametrosPAR_ALMOXARIFADOPADRAO.Value;
      DM.TBNfceItensNCI_CEST.Value:=DM.TBProdutosPRO_CEST.Value;
      DM.TBNfceItensNCI_CFOP.Value:=DM.TBProdutosPRO_CFOP.Value;
      DM.TBNfceItensNCI_CLASSFISCAL.Value:=DM.TBProdutosPRO_CLASSFISCAL.Value;
      DM.TBNfceItensNCI_CODIGOBARRAS.Value:=DM.TBProdutosPRO_CODIGOBARRAS.Value;
      DM.TBNfceItensNCI_COMISSAO.AsExtended:=DM.TBProdutosPRO_COMISSAO.AsExtended;
      if DM.TBParametrosPAR_COMISSAOPOR.Value='V' then
      DM.TBNfceItensNCI_COMISSAO.AsExtended:=DM.TBVendedoresVEN_COMISSAO.AsExtended;
      DM.TBNfceItensNCI_COMPLEMENTO.Value:='';
      DM.TBNfceItensNCI_COMPOEBASEICMS.Value:=DM.TBProdutosPRO_COMPOEBASEICMS.Value;
      DM.TBNfceItensNCI_COMPOEBASEICMSST.Value:=DM.TBProdutosPRO_COMPOEBASEICMSST.Value;
      DM.TBNfceItensNCI_CONVERSAO.AsExtended:=DM.TBProdutosPRO_CONVERSAO.AsExtended;
      if DM.TBNfceItensNCI_CONVERSAO.AsExtended=0 then DM.TBNfceItensNCI_CONVERSAO.AsExtended:=1;
      DM.TBNfceItensNCI_CSTCOFINS.Value:=DM.TBProdutosPRO_CSTCOFINS.Value;
      DM.TBNfceItensNCI_CSTICMS.Value:=DM.TBProdutosPRO_CSTICMS.Value;
      DM.TBNfceItensNCI_CSTIPI.Value:=DM.TBProdutosPRO_CSTIPI.Value;
      DM.TBNfceItensNCI_CSTPIS.Value:=DM.TBProdutosPRO_CSTPIS.Value;
      DM.TBNfceItensNCI_DESCPORC.AsExtended:=0;
      DM.TBNfceItensNCI_DESCRICAO.Value:=DM.TBProdutosPRO_NOME.Value;
      if (Trim(DM.TBParametrosPAR_TIPOAMBIENTENFCE.Value)='2') and (DM.TBNfceNFC_SEQUENCIAITEM.Value=0) then
      DM.TBNfceItensNCI_DESCRICAO.Value:='NOTA FISCAL EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL';
      DM.TBNfceItensNCI_DESCVALOR.AsExtended:=0;
      DM.TBNfceItensNCI_EXCECAO.Value:=DM.TBProdutosPRO_EXCECAO.Value;
      DM.TBNfceItensNCI_MODICMS.Value:=DM.TBProdutosPRO_MODICMS.Value;
      DM.TBNfceItensNCI_MODICMSST.Value:=DM.TBProdutosPRO_MODICMSST.Value;
      DM.TBNfceItensNCI_ORIGEM.Value:=DM.TBProdutosPRO_ORIGEM.Value;
      DM.TBNfceItensNCI_PESO.AsExtended:=DM.TBProdutosPRO_PESO.AsExtended;
      DM.TBNfceItensNCI_PRECOCUSTO.AsExtended:=DM.TBProdutosPRO_PRECOCUSTO.AsExtended;
      DM.TBNfceItensNCI_PRODUTO.Value:=DM.TBProdutosPRO_CODIGO.Value;
      DM.TBNfceItensNCI_PRODUTOREAL.Value:=DM.TBProdutosPRO_PRODUTOREAL.Value;
      DM.TBNfceItensNCI_QUANTIDADE.AsExtended:=Quantidade;
      DM.TBNfceItensNCI_TIPO.Value:=DM.TBProdutosPRO_TIPO.Value;
      DM.TBNfceItensNCI_UNIDADE.Value:=DM.TBProdutosPRO_UNIDADE.Value;

      //preco pela tabela do cliente (sem tabela, o preco de venda).
      Tabela:=Trim(DM.TBClientesCLI_TABELAPRECO.Value);
      if Tabela='1' then DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECO1.AsExtended else
      if Tabela='2' then DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECO2.AsExtended else
      if Tabela='3' then DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECO3.AsExtended else
      if Tabela='4' then DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECO4.AsExtended else
      if Tabela='5' then DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECO5.AsExtended else
      if Tabela='6' then DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECO6.AsExtended else
      DM.TBNfceItensNCI_VALORUNIT.AsExtended:=DM.TBProdutosPRO_PRECOVENDA.AsExtended;
      if DM.TBNfceItensNCI_VALORUNIT.AsExtended<=0 then
      raise Exception.Create('Produto sem preço de venda: '+DM.TBProdutosPRO_NOME.Value);

      //reforma tributaria pela regra fiscal do produto.
      DM.TBNfceItensNCI_ALIQCBS.AsExtended:=DM.TBRegrasFiscaisRGF_ALIQCBS.AsExtended;
      DM.TBNfceItensNCI_ALIQCBSRED.AsExtended:=DM.TBRegrasFiscaisCLT_ALIQCBSRED_IC.AsExtended;
      DM.TBNfceItensNCI_ALIQIBSMUN.AsExtended:=DM.TBRegrasFiscaisRGF_ALIQIBSMUN.AsExtended;
      DM.TBNfceItensNCI_ALIQIBSMUNRED.AsExtended:=DM.TBRegrasFiscaisCLT_ALIQIBSRED_IC.AsExtended;
      DM.TBNfceItensNCI_ALIQIBSUF.AsExtended:=DM.TBRegrasFiscaisRGF_ALIQIBSUF.AsExtended;
      DM.TBNfceItensNCI_ALIQIBSUFRED.AsExtended:=DM.TBRegrasFiscaisCLT_ALIQIBSRED_IC.AsExtended;
      DM.TBNfceItensNCI_ALIQIS.AsExtended:=DM.TBRegrasFiscaisRGF_ALIQIS.AsExtended;
      DM.TBNfceItensNCI_CBSCREDITOPRES.Value:=DM.TBRegrasFiscaisRGF_CREDITOPRES.Value;
      DM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value:=DM.TBRegrasFiscaisRGF_CLASSTRIBIBSCBS.Value;
      DM.TBNfceItensNCI_CLASSTRIBIS.Value:=DM.TBRegrasFiscaisRGF_CLASSTRIBIS.Value;
      DM.TBNfceItensNCI_CSTIBSCBS.Value:=Copy(DM.TBRegrasFiscaisRGF_CLASSTRIBIBSCBS.Value,1,3);
      DM.TBNfceItensNCI_CSTIS.Value:=Copy(DM.TBRegrasFiscaisRGF_CLASSTRIBIS.Value,1,3);
      DM.TBNfceItensNCI_IBSCREDITOPRES.Value:=DM.TBRegrasFiscaisRGF_CREDITOPRES.Value;
      DM.TBNfceItens.Post; //TBNfceItensBeforePost: calculos do item.
      DM.TBNfceItens.Close;

      Auditoria(DM,Apelido);
      DM.CalcularTotaisNFCe(True);
      FormMain.Logar(PrefixLog+'(item) cupom '+NFC_CODIGO.ToString+', produto '+Produto.ToString);
      Result:=Cupom(DM,NFC_CODIGO);
    except on ex:Exception do
      begin
        if DM.TBNfceItens.State in [dsEdit,dsInsert] then DM.TBNfceItens.Cancel;
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(item) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
  end;
end;

function CancelarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//CancelarItem1Click: NFC_CODIGO e SEQUENCIA (o numero do item). Renumera os itens e recalcula (TBNfceItensAfterDelete do Firenet).
var NFC_CODIGO, Sequencia: Integer;
begin
  try
    NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
    Sequencia:=SoNumeros(Req.ContentFields.Field('SEQUENCIA').AsString);
    AbrirCupom(DM,NFC_CODIGO);
    AbrirItensNfce(DM);
    if not DM.TBNfceItens.Locate('NCI_SEQUENCIA',Sequencia,[]) then
    raise Exception.Create('Item '+Sequencia.ToString+' não encontrado.');
    DM.TBNfceItens.Delete;
    DM.TBNfceItens.Close;
    RecriarSequencialItensNfce(DM,NFC_CODIGO);
    AbrirNfce(DM,NFC_CODIGO);
    Auditoria(DM,ApelidoUsuario(Req));
    DM.CalcularTotaisNFCe(True);
    FormMain.Logar(PrefixLog+'(cancelaritem) cupom '+NFC_CODIGO.ToString+', item '+Sequencia.ToString);
    Result:=Cupom(DM,NFC_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
      FormMain.Logar(PrefixLog+'(cancelaritem) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function IdentificarCliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//IdentificarCliente1Click: NFC_CODIGO (0 = comeca uma venda), CLI_CODIGO e/ou CPF (consumidor so com o CPF: cliente 1 + NFC_CPF).
var
  NFC_CODIGO, Cliente: Integer;
  CPF: String;
  Q: TFDQuery;
begin
  Q:=NovaQ(DM);
  try
    try
      NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
      Cliente:=SoNumeros(Req.ContentFields.Field('CLI_CODIGO').AsString);
      CPF:=SoDigitos(Req.ContentFields.Field('CPF').AsString);
      if Cliente=0 then Cliente:=1;
      if (CPF<>'') and (Length(CPF)<>11) and (Length(CPF)<>14) then
      raise Exception.Create('CPF/CNPJ inválido.');

      Q.SQL.Text:='select CLI_CODIGO, CLI_NOME, CLI_CNPJ, CLI_CPF, CLI_ENDERECO, CLI_NUMERO, CLI_BAIRRO, CLI_CIDADE, CLI_CIDADECODIGO, '+
                  'CLI_COMPLEMENTO, CLI_TABELAPRECO, CLI_ESTADO, CLI_ESTADOCODIGO, CLI_CEP, CLI_FONE1, CLI_IE '+
                  'from CLIENTES where CLI_CODIGO=:cliente';
      Q.ParamByName('cliente').AsInteger:=Cliente;
      Q.Open;
      if Q.IsEmpty then
      raise Exception.Create('Cliente não encontrado.');

      if NFC_CODIGO=0 then NFC_CODIGO:=IniciarVenda(DM,Req,'');
      AbrirCupom(DM,NFC_CODIGO);
      DM.TBNfce.Edit;
      DM.TBNfceNFC_CLIENTE.Value:=Q.FieldByName('CLI_CODIGO').AsInteger;
      DM.TBNfceNFC_NOME.Value:=Q.FieldByName('CLI_NOME').AsString;
      DM.TBNfceNFC_CNPJ.Value:=Q.FieldByName('CLI_CNPJ').AsString;
      DM.TBNfceNFC_CPF.Value:=Q.FieldByName('CLI_CPF').AsString;
      if CPF<>'' then
      begin
        DM.TBNfceNFC_CNPJ.Value:='';
        DM.TBNfceNFC_CPF.Value:='';
        if Length(CPF)=14 then DM.TBNfceNFC_CNPJ.Value:=CPF else DM.TBNfceNFC_CPF.Value:=CPF;
      end;
      DM.TBNfceNFC_ENDERECO.Value:=Q.FieldByName('CLI_ENDERECO').AsString;
      DM.TBNfceNFC_NUMERO.Value:=Q.FieldByName('CLI_NUMERO').AsString;
      DM.TBNfceNFC_BAIRRO.Value:=Q.FieldByName('CLI_BAIRRO').AsString;
      DM.TBNfceNFC_CIDADE.Value:=Q.FieldByName('CLI_CIDADE').AsString;
      DM.TBNfceNFC_CIDADECODIGO.Value:=Q.FieldByName('CLI_CIDADECODIGO').AsInteger;
      DM.TBNfceNFC_COMPLEMENTO.Value:=Q.FieldByName('CLI_COMPLEMENTO').AsString;
      DM.TBNfceNFC_TABELAPRECO.Value:=Q.FieldByName('CLI_TABELAPRECO').AsString;
      DM.TBNfceNFC_ESTADO.Value:=Q.FieldByName('CLI_ESTADO').AsString;
      DM.TBNfceNFC_ESTADOCODIGO.Value:=Q.FieldByName('CLI_ESTADOCODIGO').AsInteger;
      DM.TBNfceNFC_CEP.Value:=Q.FieldByName('CLI_CEP').AsString;
      DM.TBNfceNFC_FONE1.Value:=Q.FieldByName('CLI_FONE1').AsString;
      DM.TBNfceNFC_IE.Value:=Q.FieldByName('CLI_IE').AsString;
      Auditoria(DM,ApelidoUsuario(Req));
      DM.TBNfce.Post;
      Result:=Cupom(DM,NFC_CODIGO);
    except on ex:Exception do
      begin
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(cliente) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
  end;
end;

function IdentificarVendedor(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//IdentificarVendedor1Click: NFC_CODIGO e VEN_CODIGO.
var NFC_CODIGO, Vendedor: Integer;
begin
  try
    NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
    Vendedor:=SoNumeros(Req.ContentFields.Field('VEN_CODIGO').AsString);
    AbrirCupom(DM,NFC_CODIGO);
    DM.TBVendedores.Close;
    DM.TBVendedores.ParamByName('codigo').AsInteger:=Vendedor;
    DM.TBVendedores.Open;
    if DM.TBVendedores.IsEmpty then
    raise Exception.Create('Vendedor não encontrado.');
    DM.TBNfce.Edit;
    DM.TBNfceNFC_VENDEDOR.Value:=Vendedor;
    Auditoria(DM,ApelidoUsuario(Req));
    DM.TBNfce.Post;
    Result:=Cupom(DM,NFC_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
      FormMain.Logar(PrefixLog+'(vendedor) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ListarDavs(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//ListarDAVs do FormVendasLoc: pedidos DAV finalizados que ainda nao viraram NFC-e.
begin
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select VED_CODIGO, VED_CLIENTE, CLI_NOME, VED_DTEMISSAO, VED_VENDEDOR, VEN_NOME, VED_VALORTOTAL from VENDAS '+
      'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
      'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
      'where VED_DAV=''S'' and VED_STATUS=''F'' and VED_NFCE is null order by CLI_NOME';
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONArray);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(davs) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function CarregarDav(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//LocalizarDAV1Click + CriarNfcePorPedido do FormNfceCaixa: VED_CODIGO. A NFC-e nova recebe a capa e os itens do pedido (pelos campos
//de mesmo nome: NFC_x = VED_x e NCI_x = VEI_x), o NFC_VENDA, e o pedido recebe o VED_NFCE.
const
  NaoCopiarCapa=',CODIGO,STATUS,CHAVEACESSO,CODIGONUMERICO,MODELO,SERIE,TIPOEMISSAO,FINALIDADE,CONTINGENCIA,DTCADASTRO,HRCADASTRO,'+
                'DTEMISSAO,DTATUALIZACAO,HRATUALIZACAO,USUARIO,NFE,NFCE,NOTA,VENDA,PROTOCOLO,PROTOCOLODH,SEQUENCIAITEM,DAV,';
var
  Venda, NFC_CODIGO, i: Integer;
  QV, QI: TFDQuery;
  F, Destino: TField;
  Sufixo, Apelido: String;
begin
  QV:=NovaQ(DM);
  QI:=NovaQ(DM);
  try
    try
      Venda:=SoNumeros(Req.ContentFields.Field('VED_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      QV.SQL.Text:='select * from VENDAS where VED_CODIGO=:codigo';
      QV.ParamByName('codigo').AsInteger:=Venda;
      QV.Open;
      if QV.IsEmpty then
      raise Exception.Create('Pedido não encontrado.');
      if (QV.FieldByName('VED_DAV').AsString<>'S') or (QV.FieldByName('VED_STATUS').AsString<>'F') or
         (QV.FieldByName('VED_NFCE').AsInteger<>0) then
      raise Exception.Create('O pedido '+Venda.ToString+' não é um DAV disponível para o caixa.');

      DM.TBNfce.Close;
      DM.TBNfce.ParamByName('codigo').AsInteger:=-1;
      DM.TBNfce.Open;
      DM.TBNfce.Insert; //TBNfceAfterInsert: padroes.
      for i:=0 to DM.TBNfce.FieldCount-1 do
      begin
        F:=DM.TBNfce.Fields[i];
        if not F.FieldName.StartsWith('NFC_') then Continue;
        Sufixo:=Copy(F.FieldName,5,MaxInt);
        if Pos(','+Sufixo+',',NaoCopiarCapa)>0 then Continue;
        Destino:=QV.FindField('VED_'+Sufixo);
        if Assigned(Destino) and not Destino.IsNull then F.Value:=Destino.Value;
      end;
      DM.TBNfceNFC_VENDA.Value:=Venda;
      DM.TBNfceNFC_DTEMISSAO.Value:=Date;
      Auditoria(DM,Apelido);
      DM.TBNfce.Post;
      NFC_CODIGO:=DM.TBNfceNFC_CODIGO.Value;
      GerarChaveNovaNfce(DM);

      QI.SQL.Text:='select * from VENDASITENS where VEI_VENDA=:venda order by VEI_SEQUENCIA, VEI_CODIGO';
      QI.ParamByName('venda').AsInteger:=Venda;
      QI.Open;
      AbrirNfce(DM,NFC_CODIGO);
      AbrirItensNfce(DM);
      while not QI.Eof do
      begin
        DM.TBNfceItens.Insert;
        for i:=0 to DM.TBNfceItens.FieldCount-1 do
        begin
          F:=DM.TBNfceItens.Fields[i];
          if not F.FieldName.StartsWith('NCI_') then Continue;
          Sufixo:=Copy(F.FieldName,5,MaxInt);
          if (Sufixo='CODIGO') or (Sufixo='NOTA') then Continue;
          Destino:=QI.FindField('VEI_'+Sufixo);
          if Assigned(Destino) and not Destino.IsNull then F.Value:=Destino.Value;
        end;
        DM.TBNfceItensNCI_NOTA.Value:=NFC_CODIGO;
        DM.TBNfceItens.Post;
        QI.Next;
      end;
      DM.TBNfceItens.Close;
      RecriarSequencialItensNfce(DM,NFC_CODIGO);

      QI.Close;
      QI.SQL.Text:='update VENDAS set VED_NFCE=:nfce where VED_CODIGO=:codigo';
      QI.ParamByName('nfce').AsInteger:=NFC_CODIGO;
      QI.ParamByName('codigo').AsInteger:=Venda;
      QI.ExecSQL;

      AbrirNfce(DM,NFC_CODIGO);
      DM.CalcularTotaisNFCe(True);
      FormMain.Logar(PrefixLog+'(dav) pedido '+Venda.ToString+' -> cupom '+NFC_CODIGO.ToString);
      Result:=Cupom(DM,NFC_CODIGO);
    except on ex:Exception do
      begin
        if DM.TBNfceItens.State in [dsEdit,dsInsert] then DM.TBNfceItens.Cancel;
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(dav) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    QI.Free;
    QV.Free;
  end;
end;

function CancelarCupom(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//CancelarCupom1Click com venda em andamento (cupom nunca enviado): status I. Se veio de um DAV, o pedido volta para aberto
//(VED_STATUS='A', VED_DAV='N', decisao do usuario) e o numero fica para inutilizar; senao, o numero e reaproveitado na proxima venda.
var
  NFC_CODIGO: Integer;
  Q: TFDQuery;
  Apelido: String;
begin
  Q:=NovaQ(DM);
  try
    try
      NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      AbrirCupom(DM,NFC_CODIGO);
      DM.TBNfce.Edit;
      DM.TBNfceNFC_STATUS.Value:='I';
      DM.TBNfceNFC_MOTIVOINUTILIZACAO.Value:='O CUPOM FOI CANCELADO ANTES DO ENVIO. COMPRA CANCELADA.';
      Auditoria(DM,Apelido);
      DM.TBNfce.Post;
      if DM.TBNfceNFC_VENDA.Value<>0 then
      begin
        Q.SQL.Text:='update VENDAS set VED_STATUS=''A'', VED_DAV=''N'' where VED_CODIGO=:codigo';
        Q.ParamByName('codigo').AsInteger:=DM.TBNfceNFC_VENDA.Value;
        Q.ExecSQL;
      end;
      LogNfce(DM,NFC_CODIGO,'CUPOM CANCELADO ANTES DO ENVIO','Cancelado no caixa por '+Apelido+'.',Apelido);
      FormMain.Logar(PrefixLog+'(cancelarcupom) '+NFC_CODIGO.ToString);
      Result:=RetornoOK(TJSONString.Create('Cupom '+NFC_CODIGO.ToString+' cancelado.'));
    except on ex:Exception do
      begin
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(cancelarcupom) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
  end;
end;

function Pagamentos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormCreate do FormNfcePagamento: as condicoes de pagamento do cupom (CPG_CUPOM='S'); a CPG_PADRAO='S' comeca com o total.
begin
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select CPG_CODIGO, CPG_DESCRICAO, CPG_MEIOPAGAMENTO, CPG_PADRAO, CPG_TOTALPARCELAS from CONDICOES '+
      'where CPG_CUPOM=''S'' order by CPG_DESCRICAO';
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONArray);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(pagamentos) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Desconto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormNfceAlterarDesconto: VALOR (em reais) ou PERCENTUAL. Zera o acrescimo e distribui o desconto pelos itens na proporcao do valor
//bruto (o ultimo item fica com o residuo do arredondamento).
var
  NFC_CODIGO, Total, Atual: Integer;
  TotalBruto, DescontoTotal, Porcentagem, DescontoItem, Soma: Extended;
  Q: TFDQuery;
begin
  Q:=NovaQ(DM);
  try
    try
      NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
      AbrirCupom(DM,NFC_CODIGO);
      Q.SQL.Text:='select sum(NCI_VALORTOTALBRUTO), count(*) from NFCEITENS where NCI_NOTA=:nota';
      Q.ParamByName('nota').AsInteger:=NFC_CODIGO;
      Q.Open;
      TotalBruto:=Q.Fields[0].AsExtended;
      Total:=Q.Fields[1].AsInteger;
      Q.Close;
      if (Total=0) or (TotalBruto<=0) then
      raise Exception.Create('O cupom não tem itens.');

      Porcentagem:=Req.ContentFields.Field('PERCENTUAL').AsFloat;
      if Porcentagem>0 then
      DescontoTotal:=Decimais((TotalBruto/100.0)*Porcentagem,2) else
      DescontoTotal:=Decimais(Req.ContentFields.Field('VALOR').AsFloat,2);
      if (DescontoTotal<0) or (DescontoTotal>=TotalBruto) then
      raise Exception.Create('Desconto inválido.');

      //zera o acrescimo.
      Q.SQL.Text:='update NFCEITENS set NCI_VALORACESSORIAS=0 where NCI_NOTA=:nota';
      Q.ParamByName('nota').AsInteger:=NFC_CODIGO;
      Q.ExecSQL;

      Soma:=0;
      Atual:=0;
      AbrirItensNfce(DM);
      DM.TBNfceItens.First;
      while not DM.TBNfceItens.Eof do
      begin
        Inc(Atual);
        DM.TBNfceItens.Edit;
        if Atual<Total then
        begin
          DescontoItem:=Decimais((DM.TBNfceItensNCI_VALORTOTALBRUTO.AsExtended/TotalBruto)*DescontoTotal,2);
          Soma:=Soma+DescontoItem;
        end else
        DescontoItem:=Decimais(DescontoTotal-Soma,2);
        DM.TBNfceItensNCI_VALORACESSORIAS.AsExtended:=0;
        DM.TBNfceItensNCI_DESCVALOR.AsExtended:=DescontoItem;
        if DM.TBNfceItensNCI_VALORTOTALBRUTO.AsExtended>0 then
        DM.TBNfceItensNCI_DESCPORC.AsExtended:=(DescontoItem/DM.TBNfceItensNCI_VALORTOTALBRUTO.AsExtended)*100 else
        DM.TBNfceItensNCI_DESCPORC.AsExtended:=0;
        DM.TBNfceItens.Post;
        DM.TBNfceItens.Next;
      end;
      DM.TBNfceItens.Close;
      AbrirNfce(DM,NFC_CODIGO);
      Auditoria(DM,ApelidoUsuario(Req));
      DM.CalcularTotaisNFCe(True);
      Result:=Cupom(DM,NFC_CODIGO);
    except on ex:Exception do
      begin
        if DM.TBNfceItens.State in [dsEdit,dsInsert] then DM.TBNfceItens.Cancel;
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(desconto) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
  end;
end;

function Acrescimo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormNfceAlterarAcrescimo: VALOR (em reais). Zera o desconto e divide o acrescimo igual pelos itens (NCI_VALORACESSORIAS); a diferenca
//do arredondamento vai para o primeiro item.
var
  NFC_CODIGO, Total, Primeiro: Integer;
  Valor, PorItem: Extended;
  Q: TFDQuery;
begin
  Q:=NovaQ(DM);
  try
    try
      NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
      Valor:=Decimais(Req.ContentFields.Field('VALOR').AsFloat,2);
      if Valor<0 then
      raise Exception.Create('Acréscimo inválido.');
      AbrirCupom(DM,NFC_CODIGO);
      Q.SQL.Text:='select count(*), min(NCI_CODIGO) from NFCEITENS where NCI_NOTA=:nota';
      Q.ParamByName('nota').AsInteger:=NFC_CODIGO;
      Q.Open;
      Total:=Q.Fields[0].AsInteger;
      Primeiro:=Q.Fields[1].AsInteger;
      Q.Close;
      if Total=0 then
      raise Exception.Create('O cupom não tem itens.');
      PorItem:=Decimais(Valor/Total,2);

      AbrirItensNfce(DM);
      DM.TBNfceItens.First;
      while not DM.TBNfceItens.Eof do
      begin
        DM.TBNfceItens.Edit;
        DM.TBNfceItensNCI_DESCPORC.AsExtended:=0;
        DM.TBNfceItensNCI_DESCVALOR.AsExtended:=0;
        if DM.TBNfceItensNCI_CODIGO.Value=Primeiro then
        DM.TBNfceItensNCI_VALORACESSORIAS.AsExtended:=Decimais(PorItem+(Valor-PorItem*Total),2) else
        DM.TBNfceItensNCI_VALORACESSORIAS.AsExtended:=PorItem;
        DM.TBNfceItens.Post;
        DM.TBNfceItens.Next;
      end;
      DM.TBNfceItens.Close;
      AbrirNfce(DM,NFC_CODIGO);
      Auditoria(DM,ApelidoUsuario(Req));
      DM.CalcularTotaisNFCe(True);
      Result:=Cupom(DM,NFC_CODIGO);
    except on ex:Exception do
      begin
        if DM.TBNfceItens.State in [dsEdit,dsInsert] then DM.TBNfceItens.Cancel;
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(acrescimo) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
  end;
end;

function Finalizar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//FormNfcePagamento.FinalizarVenda: NFC_CODIGO e PAGAMENTOS = JSON [{CPG_CODIGO, VALOR}]. Grava as formas de pagamento e emite.
//Devolve {SITUACAO: AUTORIZADA | CONTINGENCIA | OFFLINE | PENDENTE, MENSAGEM, NFC_CODIGO (o cupom a imprimir), PROTOCOLO, LOG, NFCE}.
var
  NFC_CODIGO, NovoCodigo, Condicao, VendedorCaixa, i: Integer;
  Lista: TJSONArray;
  Item: TJSONValue;
  Valor, Soma, Total: Extended;
  Apelido, Situacao, Mensagem, Meio, Justificativa: String;
  Entrada: TDateTime;
  Emissor: TNfceEmissor;
  R: TNfceRetorno;
  Log: TStringList;
  Retorno: TJSONObject;
  Q: TFDQuery;
begin
  Lista:=nil;
  Emissor:=nil;
  Log:=TStringList.Create;
  Q:=NovaQ(DM);
  try
    try
      NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      if DM.TBParametrosPAR_REFORMATRIBUTARIA.AsString<>'S' then
      raise Exception.Create('A NFC-e do Angus usa o leiaute da reforma tributária: ative o parâmetro Reforma Tributária da empresa.');
      AbrirCupom(DM,NFC_CODIGO);
      DM.CalcularTotaisNFCe(True);
      Total:=DM.TBNfceNFC_VALORTOTAL.AsExtended;
      if Total<=0 then
      raise Exception.Create('A venda está com valor zero.');

      Q.SQL.Text:='select count(*), sum(iif(coalesce(NCI_CSTIBSCBS,'''')='''',1,0)) from NFCEITENS where NCI_NOTA=:nota';
      Q.ParamByName('nota').AsInteger:=NFC_CODIGO;
      Q.Open;
      if Q.Fields[0].AsInteger=0 then
      raise Exception.Create('A venda não contém itens.');
      if Q.Fields[1].AsInteger>0 then
      raise Exception.Create('Há itens sem a classificação tributária do IBS/CBS (regra fiscal do produto).');
      Q.Close;

      {$REGION 'Formas de pagamento (FormNfcePagamento).'}
      Lista:=TJSONObject.ParseJSONValue(Req.ContentFields.Field('PAGAMENTOS').AsString) as TJSONArray;
      if not Assigned(Lista) or (Lista.Count=0) then
      raise Exception.Create('Informe as formas de pagamento.');
      Q.SQL.Text:='delete from NFCEPAGAMENTOS where NCP_NFCE=:nfce';
      Q.ParamByName('nfce').AsInteger:=NFC_CODIGO;
      Q.ExecSQL;
      Soma:=0;
      DM.TBNfcePagamentos.Close;
      DM.TBNfcePagamentos.ParamByName('NFC_CODIGO').AsInteger:=NFC_CODIGO;
      DM.TBNfcePagamentos.Open;
      for i:=0 to Lista.Count-1 do
      begin
        Item:=Lista.Items[i];
        Condicao:=Item.GetValue<Integer>('CPG_CODIGO',0);
        Valor:=Decimais(Item.GetValue<Double>('VALOR',0),2);
        if Valor<=0 then Continue;
        Q.SQL.Text:='select CPG_MEIOPAGAMENTO, CPG_DESCRICAO from CONDICOES where CPG_CODIGO=:condicao and CPG_CUPOM=''S''';
        Q.ParamByName('condicao').AsInteger:=Condicao;
        Q.Open;
        if Q.IsEmpty then
        raise Exception.Create('Forma de pagamento '+Condicao.ToString+' não encontrada.');
        Meio:=Q.Fields[0].AsString;
        //TBNfcePagamentosBeforePost: so o dinheiro pode passar do total (troco).
        if (Copy(Meio,1,2)<>'01') and (Valor>Total) then
        raise Exception.Create('O valor em '+Q.Fields[1].AsString+' não pode ser maior que o total da venda.');
        Q.Close;
        DM.TBNfcePagamentos.Insert;
        DM.TBNfcePagamentosNCP_NFCE.Value:=NFC_CODIGO;
        DM.TBNfcePagamentosNCP_CONDICAO.Value:=Condicao;
        DM.TBNfcePagamentosNCP_VALOR.AsExtended:=Valor;
        DM.TBNfcePagamentos.Post;
        Soma:=Soma+Valor;
      end;
      DM.TBNfcePagamentos.Close;
      if Soma<Total then
      raise Exception.Create('O valor pago ('+Format('%m',[Soma])+') é menor que o total da venda ('+Format('%m',[Total])+').');

      //TBNfcePagamentosAfterPost: valor recebido; o CalcularTotaisNFCe calcula o troco.
      AbrirNfce(DM,NFC_CODIGO);
      DM.TBNfce.Edit;
      DM.TBNfceNFC_VALORRECEBIDO.AsExtended:=Soma;
      Auditoria(DM,Apelido);
      DM.CalcularTotaisNFCe(True);
      {$ENDREGION}

      VendedorCaixa:=VendedorUsuario(DM,Req);
      if VendedorCaixa=0 then VendedorCaixa:=DM.TBNfceNFC_VENDEDOR.Value;
      SincronizarTipoEmissao(DM,Apelido);
      Emissor:=CriarEmissorNfce(DM,Empresa);

      if Online(DM) then
      begin
        {$REGION 'Emissao normal.'}
        R:=Emissor.Enviar;
        LogNfce(DM,NFC_CODIGO,IfThen(R.Autorizada,'Envio NFCe','Erro transmissao NFCe'),R.Log,Apelido);
        if R.Autorizada then
        begin
          AbrirNfce(DM,NFC_CODIGO);
          DM.TBNfce.Edit;
          DM.TBNfceNFC_PROTOCOLO.Value:=Copy(R.Protocolo,1,DM.TBNfceNFC_PROTOCOLO.Size);
          DM.TBNfceNFC_PROTOCOLODH.Value:=Copy(R.DhRecbto,1,DM.TBNfceNFC_PROTOCOLODH.Size);
          DM.TBNfceNFC_QRCODE.Value:=Copy(R.QRCode,1,DM.TBNfceNFC_QRCODE.Size);
          DM.TBNfce.Post;
          ConcluirNfce(DM,Apelido,VendedorCaixa,True,Log);
          Situacao:='AUTORIZADA';
          Mensagem:='Nota autorizada com sucesso! Protocolo: '+R.Protocolo;
          NovoCodigo:=NFC_CODIGO;
        end else
        if R.ErroComunicacao then
        begin
          //a SEFAZ nao respondeu: o cupom fica pendente de consulta, liga a contingencia e emite uma copia off-line com numero novo.
          AbrirNfce(DM,NFC_CODIGO);
          DM.TBNfce.Edit;
          DM.TBNfceNFC_CONTINGENCIA.Value:='P';
          DM.TBNfce.Post;
          EntrarEmContingencia(DM,NFC_CODIGO,Apelido);
          NovoCodigo:=DuplicarNfce(DM,Apelido);
          R:=Emissor.GerarOffline(DM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value,Now);
          AbrirNfce(DM,NovoCodigo);
          DM.TBNfce.Edit;
          DM.TBNfceNFC_CONTINGENCIA.Value:='S';
          DM.TBNfceNFC_QRCODE.Value:=Copy(R.QRCode,1,DM.TBNfceNFC_QRCODE.Size);
          DM.TBNfce.Post;
          LogNfce(DM,NovoCodigo,'EMISSAO OFF-LINE','Cópia da NFC-e '+NFC_CODIGO.ToString+', que ficou pendente de consulta.'+#13#10+R.Log,Apelido);
          ConcluirNfce(DM,Apelido,VendedorCaixa,False,Log);
          Situacao:='CONTINGENCIA';
          Mensagem:='A SEFAZ não respondeu. O caixa entrou em contingência off-line: a venda foi emitida no cupom '+NovoCodigo.ToString+
                    ' (off-line), e o cupom '+NFC_CODIGO.ToString+' ficou pendente de consulta. Transmita as notas off-line quando a '+
                    'SEFAZ voltar (tela de contingências).';
        end else
        if R.CStat=204 then
        begin
          AbrirNfce(DM,NFC_CODIGO);
          DM.TBNfce.Edit;
          DM.TBNfceNFC_CONTINGENCIA.Value:='P';
          DM.TBNfce.Post;
          Situacao:='PENDENTE';
          Mensagem:='Este cupom está em duplicidade e agora está pendente de consulta do protocolo de autorização. Consulte-o na tela de '+
                    'contingências e, se necessário, gere um novo cupom.';
          NovoCodigo:=NFC_CODIGO;
        end else
        raise Exception.Create('NFC-e rejeitada pela SEFAZ.'+#13#10+'Código: '+R.CStat.ToString+#13#10+'Motivo: '+R.XMotivo);
        {$ENDREGION}
      end else
      begin
        {$REGION 'Contingencia off-line ja ligada (EmitirOffline(False)).'}
        if DM.TBParametrosPAR_NFCECONTINGENCIADATA.IsNull then Entrada:=Now else
        Entrada:=DM.TBParametrosPAR_NFCECONTINGENCIADATA.Value+Frac(DM.TBParametrosPAR_NFCECONTINGENCIAHORA.Value);
        if Trim(DM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value)='' then Justificativa:=JustificativaContingencia else
        Justificativa:=DM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value;
        R:=Emissor.GerarOffline(Justificativa,Entrada);
        AbrirNfce(DM,NFC_CODIGO);
        DM.TBNfce.Edit;
        DM.TBNfceNFC_CONTINGENCIA.Value:='S';
        DM.TBNfceNFC_QRCODE.Value:=Copy(R.QRCode,1,DM.TBNfceNFC_QRCODE.Size);
        DM.TBNfce.Post;
        LogNfce(DM,NFC_CODIGO,'EMISSAO OFF-LINE',R.Log,Apelido);
        ConcluirNfce(DM,Apelido,VendedorCaixa,False,Log);
        Situacao:='OFFLINE';
        Mensagem:='NFC-e emitida em contingência off-line. Transmita as notas off-line quando a SEFAZ voltar (tela de contingências).';
        NovoCodigo:=NFC_CODIGO;
        {$ENDREGION}
      end;

      FormMain.Logar(PrefixLog+'(finalizar) cupom '+NFC_CODIGO.ToString+': '+Situacao+' ('+NovoCodigo.ToString+')');
      AbrirNfce(DM,NovoCodigo);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('SITUACAO',Situacao);
      Retorno.AddPair('MENSAGEM',Mensagem);
      Retorno.AddPair('NFC_CODIGO',TJSONNumber.Create(NovoCodigo));
      Retorno.AddPair('PROTOCOLO',DM.TBNfceNFC_PROTOCOLO.Value);
      Retorno.AddPair('LOG',Log.Text);
      Retorno.AddPair('NFCE',RegistroNfce(DM));
      Result:=RetornoOK(Retorno);
    except on ex:Exception do
      begin
        if DM.TBNfcePagamentos.State in [dsEdit,dsInsert] then DM.TBNfcePagamentos.Cancel;
        if DM.TBNfce.State in [dsEdit,dsInsert] then DM.TBNfce.Cancel;
        FormMain.Logar(PrefixLog+'(finalizar) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Q.Free;
    Log.Free;
    Emissor.Free;
    Lista.Free;
  end;
end;

function Contingencia(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//LigarDesligarContingencia1Click: LIGAR = S ou N.
var
  Apelido: String;
  Retorno: TJSONObject;
begin
  try
    Apelido:=ApelidoUsuario(Req);
    if Req.ContentFields.Field('LIGAR').AsString='S' then
    EntrarEmContingencia(DM,0,Apelido) else
    begin
      DM.TBParametros.Edit;
      DM.TBParametrosPAR_NFCECONTINGENCIADATA.Clear;
      DM.TBParametrosPAR_NFCECONTINGENCIAHORA.Clear;
      DM.TBParametrosPAR_NFCECONTINGENCIAJUST.Clear;
      DM.TBParametrosPAR_NFCETIPOEMISSAO.Value:='1 - NORMAL';
      DM.TBParametros.Post;
      FormMain.Logar(PrefixLog+'(contingencia) desligada por '+Apelido);
    end;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('PAR_NFCETIPOEMISSAO',DM.TBParametrosPAR_NFCETIPOEMISSAO.Value);
    Retorno.AddPair('ONLINE',IfThen(Online(DM),'S','N'));
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      if DM.TBParametros.State in [dsEdit,dsInsert] then DM.TBParametros.Cancel;
      FormMain.Logar(PrefixLog+'(contingencia) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function StatusServico(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//Consultas2Click/ConsultarStatusDoServico1Click: o retorno vai como texto (LOG).
var
  Emissor: TNfceEmissor;
  R: TNfceRetorno;
  Retorno: TJSONObject;
begin
  Emissor:=nil;
  try
    try
      Emissor:=CriarEmissorNfce(DM,Empresa);
      R:=Emissor.StatusServico;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('CSTAT',TJSONNumber.Create(R.CStat));
      Retorno.AddPair('XMOTIVO',R.XMotivo);
      Retorno.AddPair('LOG',R.Log);
      Result:=RetornoOK(Retorno);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(statusservico) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Emissor.Free;
  end;
end;

//###### AUXILIARES #######

function NovaQ(DM: TDMFirenet): TFDQuery;
begin
  Result:=TFDQuery.Create(nil);
  Result.Connection:=DM.FDConnection1;
end;

procedure Auditoria(DM: TDMFirenet; const Apelido: String);
//TBNfceBeforePost do Firenet (sem o calculo, que as rotas chamam pelo CalcularTotaisNFCe). A TBNfce precisa estar em Edit/Insert.
begin
  if not (DM.TBNfce.State in [dsEdit,dsInsert]) then DM.TBNfce.Edit;
  DM.TBNfceNFC_DTATUALIZACAO.Value:=Date;
  DM.TBNfceNFC_HRATUALIZACAO.Value:=Time;
  DM.TBNfceNFC_USUARIO.Value:=Copy(Apelido,1,DM.TBNfceNFC_USUARIO.Size);
end;

procedure AbrirCupom(DM: TDMFirenet; NFC_CODIGO: Integer);
//o cupom do caixa: em aberto, sem protocolo e sem contingencia.
begin
  if NFC_CODIGO=0 then
  raise Exception.Create('Não existe venda em andamento.');
  AbrirNfce(DM,NFC_CODIGO);
  ConferirNfceAberta(DM);
  if DM.TBNfceNFC_CONTINGENCIA.Value<>'N' then
  raise Exception.Create('Este cupom já foi emitido (contingência). Comece uma nova venda.');
end;

function Cupom(DM: TDMFirenet; NFC_CODIGO: Integer; Extra: TJSONObject = nil): TJSONObject;
begin
  AbrirNfce(DM,NFC_CODIGO);
  Result:=RetornoOK(RegistroNfce(DM));
end;

function Online(DM: TDMFirenet): Boolean;
//EmissaoOnline do DataMod do Firenet.
begin
  Result:=Copy(Trim(DM.TBParametrosPAR_NFCETIPOEMISSAO.Value),1,1)<>'9';
end;

function IniciarVenda(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): Integer;
//IniciarVenda do FormNfceCaixa: reaproveita o ultimo cupom cancelado antes do envio (status I, sem pedido e sem inutilizacao) se ele nao
//existe na SEFAZ; senao, NFC-e nova com o consumidor final, a CFOP e a condicao padrao e o vendedor do usuario.
var
  Q: TFDQuery;
  Codigo, Vendedor: Integer;
  Apelido: String;
  Emissor: TNfceEmissor;
  R: TNfceRetorno;
  Reaproveitar: Boolean;
begin
  Apelido:=ApelidoUsuario(Req);
  Vendedor:=VendedorUsuario(DM,Req);
  DM.TBClientes.Close;
  DM.TBClientes.ParamByName('codigo').AsInteger:=1;
  DM.TBClientes.Open;
  if DM.TBClientes.IsEmpty then
  raise Exception.Create('O cliente 1 (consumidor final) não está cadastrado.');

  Result:=0;
  Q:=NovaQ(DM);
  try
    if Online(DM) then
    begin
      Q.SQL.Text:='select first(1) NFC_CODIGO, NFC_CHAVEACESSO, NFC_DTEMISSAO from NFCE where NFC_VENDA is null and NFC_STATUS=''I'' and '+
                  '(NFC_PROTOCOLOINUT is null or NFC_PROTOCOLOINUT='''') order by NFC_CODIGO desc';
      Q.Open;
      if not Q.IsEmpty then
      begin
        Codigo:=Q.FieldByName('NFC_CODIGO').AsInteger;
        Reaproveitar:=False;
        Emissor:=CriarEmissorNfce(DM,San(Req.ContentFields.Field('empresa').AsString));
        try
          try
            R:=Emissor.Consultar(Q.FieldByName('NFC_DTEMISSAO').AsDateTime,Q.FieldByName('NFC_CHAVEACESSO').AsString);
            Reaproveitar:=R.CStat=217; //NaoExisteNaSefaz.
          except
            Reaproveitar:=False;
          end;
        finally
          Emissor.Free;
        end;
        Q.Close;
        if Reaproveitar then
        begin
          //trava: so um caixa pega o numero.
          Q.SQL.Text:='update NFCE set NFC_STATUS=''A'', NFC_USUARIO=:usuario where NFC_CODIGO=:codigo and NFC_STATUS=''I''';
          Q.ParamByName('usuario').AsString:=Copy(Apelido,1,DM.TBNfceNFC_USUARIO.Size);
          Q.ParamByName('codigo').AsInteger:=Codigo;
          Q.ExecSQL;
          if Q.RowsAffected=1 then
          begin
            Q.SQL.Text:='delete from NFCEITENS where NCI_NOTA=:nota';
            Q.ParamByName('nota').AsInteger:=Codigo;
            Q.ExecSQL;
            Q.SQL.Text:='delete from NFCEPAGAMENTOS where NCP_NFCE=:nota';
            Q.ParamByName('nota').AsInteger:=Codigo;
            Q.ExecSQL;
            AbrirNfce(DM,Codigo);
            DM.TBNfce.Edit;
            DM.TBNfceNFC_CLIENTE.Value:=1;
            DM.TBNfceNFC_NOME.Value:=DM.TBClientesCLI_NOME.Value;
            DM.TBNfceNFC_ESTADO.Value:=DM.TBClientesCLI_ESTADO.Value;
            DM.TBNfceNFC_CPF.Value:='';
            DM.TBNfceNFC_CNPJ.Value:='';
            DM.TBNfceNFC_SEQUENCIAITEM.Value:=0;
            DM.TBNfceNFC_VALORRECEBIDO.AsExtended:=0;
            DM.TBNfceNFC_DESCVALOR.AsExtended:=0;
            DM.TBNfceNFC_ACREVALOR.AsExtended:=0;
            DM.TBNfceNFC_MOTIVOINUTILIZACAO.Value:='';
            DM.TBNfceNFC_CONTINGENCIA.Value:='N';
            DM.TBNfceNFC_DTEMISSAO.Value:=Date;
            DM.TBNfceNFC_HRCADASTRO.Value:=Time;
            DM.TBNfceNFC_TIPOEMISSAO.Value:=DM.TBParametrosPAR_NFCETIPOEMISSAO.Value;
            if Vendedor<>0 then DM.TBNfceNFC_VENDEDOR.Value:=Vendedor;
            CriarChaveNfce(DM);
            Auditoria(DM,Apelido);
            DM.CalcularTotaisNFCe(True);
            LogNfce(DM,Codigo,'NUMERO REAPROVEITADO','Cupom cancelado antes do envio, reaproveitado em uma nova venda.',Apelido);
            Result:=Codigo;
          end;
        end;
      end;
      Q.Close;
    end;

    if Result=0 then
    begin
      DM.TBNfce.Close;
      DM.TBNfce.ParamByName('codigo').AsInteger:=-1;
      DM.TBNfce.Open;
      DM.TBNfce.Insert; //TBNfceAfterInsert.
      DM.TBNfceNFC_CLIENTE.Value:=1;
      DM.TBNfceNFC_ESTADO.Value:=DM.TBClientesCLI_ESTADO.Value;
      DM.TBNfceNFC_NOME.Value:=DM.TBClientesCLI_NOME.Value;
      DM.TBNfceNFC_CFOP.Value:=DM.TBParametrosPAR_CFOPPADRAO.Value;
      DM.TBNfceNFC_CONDICAO.Value:=DM.TBParametrosPAR_CONDICAOPADRAO.Value;
      if Vendedor<>0 then DM.TBNfceNFC_VENDEDOR.Value:=Vendedor;
      Auditoria(DM,Apelido);
      DM.TBNfce.Post;
      Result:=DM.TBNfceNFC_CODIGO.Value;
      GerarChaveNovaNfce(DM);
    end;
  finally
    Q.Free;
  end;
end;

procedure SincronizarTipoEmissao(DM: TDMFirenet; const Apelido: String);
//o tipo de emissao da nota (e a chave de acesso) acompanha o parametro na hora de finalizar: a contingencia pode ter sido ligada ou
//desligada depois que o cupom comecou. A nota nunca foi enviada, entao pode mudar.
begin
  if Copy(DM.TBNfceNFC_TIPOEMISSAO.Value,1,1)=Copy(DM.TBParametrosPAR_NFCETIPOEMISSAO.Value,1,1) then Exit;
  DM.TBNfce.Edit;
  DM.TBNfceNFC_TIPOEMISSAO.Value:=DM.TBParametrosPAR_NFCETIPOEMISSAO.Value;
  DM.TBNfceNFC_DTEMISSAO.Value:=Date;
  CriarChaveNfce(DM);
  Auditoria(DM,Apelido);
  DM.TBNfce.Post;
end;

procedure EntrarEmContingencia(DM: TDMFirenet; NFC_CODIGO: Integer; const Apelido: String);
//EntrarEmContingencia do FormNfcePagamento / LigarDesligarContingencia1Click: PAR_NFCETIPOEMISSAO = 9, com data, hora e justificativa.
begin
  if not Online(DM) then Exit;
  DM.TBParametros.Edit;
  DM.TBParametrosPAR_NFCETIPOEMISSAO.Value:='9 - CONTINGENCIA OFF-LINE DA NFC-E';
  DM.TBParametrosPAR_NFCECONTINGENCIADATA.Value:=Date;
  DM.TBParametrosPAR_NFCECONTINGENCIAHORA.Value:=Time;
  DM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value:=JustificativaContingencia;
  DM.TBParametros.Post;
  if NFC_CODIGO<>0 then
  LogNfce(DM,NFC_CODIGO,'ENTRADA EM CONTINGENCIA','ENTRADA EM CONTINGENCIA '+DateTimeToStr(Now)+'.',Apelido);
  FormMain.Logar(PrefixLog+'contingencia ligada por '+Apelido);
end;

function DuplicarNfce(DM: TDMFirenet; const Apelido: String): Integer;
//DuplicarNfce do FormNfcePagamento: copia a capa, os itens e os pagamentos da NFC-e atual numa nova (numero, codigo numerico, tipo de
//emissao e chave novos, NFC_CODIGONFCE = a original). Se a original veio de um DAV, o pedido passa a apontar para a nova.
const
  NaoCopiar=',NFC_CODIGO,NFC_CHAVEACESSO,NFC_CODIGONUMERICO,NFC_TIPOEMISSAO,NFC_CONTINGENCIA,NFC_PROTOCOLO,NFC_PROTOCOLODH,'+
            'NFC_PROTOCOLOCANC,NFC_PROTOCOLOCANCDH,NFC_PROTOCOLOINUT,NFC_PROTOCOLOINUTDH,NFC_QRCODE,NFC_STATUS,NFC_CODIGONFCE,'+
            'NFC_MOTIVOCANCELAMENTO,NFC_MOTIVOINUTILIZACAO,NFC_DTCADASTRO,NFC_HRCADASTRO,NFC_DTEMISSAO,';
var
  Origem, OrigemItens, OrigemPag: TFDQuery;
  Original, i: Integer;
  F, O: TField;
begin
  Original:=DM.TBNfceNFC_CODIGO.Value;
  Origem:=NovaQ(DM);
  OrigemItens:=NovaQ(DM);
  OrigemPag:=NovaQ(DM);
  try
    Origem.SQL.Text:='select * from NFCE where NFC_CODIGO=:codigo';
    Origem.ParamByName('codigo').AsInteger:=Original;
    Origem.Open;

    DM.TBNfce.Close;
    DM.TBNfce.ParamByName('codigo').AsInteger:=-1;
    DM.TBNfce.Open;
    DM.TBNfce.Insert; //TBNfceAfterInsert: tipo de emissao (agora 9) e codigo numerico novos.
    for i:=0 to DM.TBNfce.FieldCount-1 do
    begin
      F:=DM.TBNfce.Fields[i];
      if (F.FieldKind<>fkData) or (Pos(','+F.FieldName+',',NaoCopiar)>0) then Continue;
      O:=Origem.FindField(F.FieldName);
      if Assigned(O) then F.Value:=O.Value;
    end;
    DM.TBNfceNFC_CODIGONFCE.Value:=Original;
    DM.TBNfceNFC_CONTINGENCIA.Value:='S';
    DM.TBNfceNFC_STATUS.Value:='A';
    Auditoria(DM,Apelido);
    DM.TBNfce.Post;
    Result:=DM.TBNfceNFC_CODIGO.Value;
    GerarChaveNovaNfce(DM);

    OrigemItens.SQL.Text:='select * from NFCEITENS where NCI_NOTA=:codigo order by NCI_SEQUENCIA';
    OrigemItens.ParamByName('codigo').AsInteger:=Original;
    OrigemItens.Open;
    AbrirNfce(DM,Result);
    AbrirItensNfce(DM);
    while not OrigemItens.Eof do
    begin
      DM.TBNfceItens.Insert;
      for i:=0 to DM.TBNfceItens.FieldCount-1 do
      begin
        F:=DM.TBNfceItens.Fields[i];
        if (F.FieldKind<>fkData) or (F.FieldName='NCI_CODIGO') or (F.FieldName='NCI_NOTA') then Continue;
        O:=OrigemItens.FindField(F.FieldName);
        if Assigned(O) then F.Value:=O.Value;
      end;
      DM.TBNfceItensNCI_NOTA.Value:=Result;
      DM.TBNfceItens.Post;
      OrigemItens.Next;
    end;
    DM.TBNfceItens.Close;

    OrigemPag.SQL.Text:='insert into NFCEPAGAMENTOS (NCP_CODIGO, NCP_CONDICAO, NCP_NFCE, NCP_VALOR) '+
                        'select gen_id(GEN_NFCEPAGAMENTOS,1), NCP_CONDICAO, :nova, NCP_VALOR from NFCEPAGAMENTOS where NCP_NFCE=:original';
    OrigemPag.ParamByName('nova').AsInteger:=Result;
    OrigemPag.ParamByName('original').AsInteger:=Original;
    OrigemPag.ExecSQL;

    if DM.TBNfceNFC_VENDA.Value<>0 then
    begin
      OrigemPag.SQL.Text:='update VENDAS set VED_NFCE=:nfce where VED_CODIGO=:codigo';
      OrigemPag.ParamByName('nfce').AsInteger:=Result;
      OrigemPag.ParamByName('codigo').AsInteger:=DM.TBNfceNFC_VENDA.Value;
      OrigemPag.ExecSQL;
    end;

    AbrirNfce(DM,Result);
    DM.CalcularTotaisNFCe(True);
  finally
    OrigemPag.Free;
    OrigemItens.Free;
    Origem.Free;
  end;
end;

end.
