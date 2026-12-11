//Atualizacoes:
//2026.11.23 - Comissao do vendedor (NFE_COMISSAO) e representante (NFE_REPRESENTANTE = vendedor do cliente, NFE_COMISSAOREP) no inserir/atualizar, como no Firenet.
//2026.11.23 - InserirItem/AtualizarItem/ExcluirItem chamam o CalcularTotaisNFe (antes chamavam o CalcularTotaisVenda); os itens sao recalculados no TBNfeItensBeforePost, como no Firenet.
//2026.11.23 - NFI_COMISSAO/NFI_COMISSAOREP pelo SetarComissaoItem (NFE_COMISSAOPOR), no lugar do valor vindo do Angus, como na venda.
//2026.11.23 - Representante (NFE_REPRESENTANTE) vem do Angus; no inserir, sem representante, assume o vendedor. A comissao do representante e recalculada quando ele muda.
//2026.11.23 - Reforma tributaria: Atualizar/Inserir leem NFE_GOVERNAMENTAL, NFE_GOVERNAMENTALOP, NFE_GOVERNAMENTALALIQRED, NFE_NOTADEBITO e NFE_NOTACREDITO, como na venda.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.03 - Inserir: chave de acesso logo depois do Post, com o numero do GEN_NFE (GerarChaveNovaNfe do NfeComum, como o
//             TBNfeAfterPost do Firenet); antes a nota ficava sem chave.
//2026.12.03 - Op status refeita: parametros da empresa (PAR_SIGLAWS, PAR_SIGLAUF, PAR_TIPOAMBIENTE, PAR_VERSAOXML, proxy) e o certificado
//             da base (CERTIFICADOS), no lugar do certificado e da UF fixos no codigo; registrada no controle de acessos.
//2026.12.03 - Op recriarchave (Recriar Chave de Acesso do Firenet), registrada.
//2026.12.03 - Itens: reforma tributaria (GravarReformaItem, abas IBS/CBS e IS do FormNfeItens) e op regrafiscal (livre), como no
//             FormNfeItens do Firenet (o IBS UF vem da regra fiscal, RGF_ALIQIBSUF). AtualizarItem mantem o NFI_NOTA e o NFI_SEQUENCIA
//             do item (vinham do Angus, que nao manda, e ficavam 0); ReordenarItens usava NFI_VENDA, que nao existe (e NFI_NOTA).
//2026.12.03 - Itens: NFI_DIDESEMBARACOLOCAL e NFI_VALORISS eram lidos com o nome errado (NFI_DIDESENBARACOLOCAL e NFI_VALOISS) e ficavam vazios.
//2026.12.03 - Impressao e arquivos (NfeImpressao): op danfe, rel01..rel08 (NfeRel), arquivos/xml (Arquivos XML da NFe), zip (Salvar
//             ZIP XMLs como) e zipperiodo (Zipar arquivos XML), todas registradas.
//2026.12.03 - Emissao na SEFAZ (NfeEmissao): ops enviar (envio sincrono, leiaute da reforma tributaria), consultar, protocolo
//             (Informar protocolo) e recriarprocnfe, todas registradas.
//2026.12.03 - Capa: combos gravados sem o San (ele tirava virgulas e o valor nao batia com as opcoes; ex.: tipo de atendimento em branco)
//             e textos livres com San(...,0); na inclusao, combo vazio mantem o padrao do AfterInsert. Campos novos (LerCamposEmissao):
//             data de emissao, finalidade, tipo de emissao, intermediador, modelo, serie e IRRF. Destinatario e transportadora copiados
//             do cadastro a cada gravacao (CopiarCliente/CopiarTransportadora, DBEdit4Exit/DBEdit26Exit do Firenet). No atualizar, a
//             chave de acesso e recriada se mudarem o ano/mes da emissao, o modelo, a serie ou o tipo de emissao.
//2026.12.03 - Op finalizar (NfeFinalizacao: FinalizarNota1Click/FormNfeFinalizar do Firenet), registrada.
//2026.12.04 - ConferirNfeAberta: atualizar, excluir e incluir/alterar/excluir itens so com a NF-e em aberto e sem protocolo de
//             autorizacao (antes so o excluir item conferia o status, e a nota autorizada podia ser alterada).
//2026.12.04 - Ops movestoque, movfinanceiro e manual (AlterarCampo), registradas: AlterarCampoMovimentacaoEstoque1Click,
//             AlterarCampoMovimentacaoFinanceiro1Click e AlterarCalculosParaManualOuAutomatico1Click do FormNfe do Firenet.
//2026.12.04 - Ops receber e estoque (LocalizarNotanoContasaReceber1Click e LocalizarNotaNaMovimentacaoDoEstoque1Click do FormNfe),
//             registradas: contas a receber e movimentacoes do estoque geradas pela nota.
//2026.12.07 - Ops cancelar e cancelardenegada (NfeCancelamento: CancelarNota1Click/FormNfeCancelar e CancelarNotaDenegada1Click do
//             FormNfe), registradas. A op inutilizar passou a inutilizar na SEFAZ (InutilizarNFe1Click, NfeCancelamento); antes so
//             mudava o status para I.
//2026.12.07 - Op zipperiodo pelo ZipPeriodo da unit ZiparDFE: NFe, NFCe, NFSe, CTe e MDFe (FormZiparDFE do Firenet).
//2026.12.07 - Ops email e whatsapp (NfeEnvio: EnviarNFePorEmail1Click/GerarEmail e EnviarNFePorWhatsApp1Click do FormNfe), registradas.
//2026.12.07 - Op parametros: devolve tambem o PAR_NFETIPOEMISSAO (padrao do tipo de emissao da NF-e nova no Angus).
//2026.12.07 - Op atualizaritens (AtualizarItens: AtualizarItens1Click do FormNfe/FormNfeAlterarProdutos), registrada.
//2026.12.09 - Notas referenciadas (NfeReferenciadas: aba Notas Referenciadas/FormNfeReferenciadas do Firenet) e adicoes da DI do item
//             (NfeAdicoes: FormNfeItensAdicoes); ops referenciada* e adicao* registradas, referenciadas/adicoes/referenciadalocalizar
//             livres. O visualizar devolve tambem REFERENCIADAS e, em cada item, ADICOES (quantidade).
//2026.12.09 - Gerar boletos (NfeGerarBoletos: GerarBoletos1Click/FormNfeGerarBoletos do Firenet): ops boletosreceber (livre) e
//             gerarboletos (registrada). Menu Itens (NfeItensFuncoes): ops excluiritens e reordenaritens (registradas).
//2026.12.09 - ReordenarItens so faz o Commit da TRQuery1 se ela estiver ativa, como o das vendas (com o AutoCommit, o ExecSQL ja
//             encerra a transacao e o Commit dava "Transaction [TRQuery1] must be active").
//2026.12.09 - Op parametros devolve tambem o PAR_ALMOXARIFADOPADRAO e o ALM_DESCRICAO (padrao do almoxarifado do item novo, como o
//             AfterInsert da TBNfeItens do Firenet).
//2026.12.09 - Modalidade e modalidade ST do ICMS gravadas com Trim, sem o San: ele tirava os parenteses ("0 - MARGEM VALOR AGREGADO (%)"
//             virava "... %") e o valor nao batia com as opcoes do Angus, que mostrava o campo vazio.
//2026.12.10 - Op parametros devolve tambem o PAR_TIPOAMBIENTE (o Angus avisa quando a NF-e esta em homologacao).
unit Firenet.Nfes;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Status(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function RecriarChave(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AlterarCampo(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
function Movimentos(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;

function VisualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InserirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ExcluirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
procedure ReordenarItens(DM: TDMFirenet; Venda: Integer);
procedure SetarComissaoItem(DM: TDMFirenet);
procedure GravarReformaItem(DM: TDMFirenet; Req: THorseRequest);
function RegraFiscalItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
procedure LerCamposEmissao(DM: TDMFirenet; Req: THorseRequest; Inserindo: Boolean);
procedure CopiarCliente(DM: TDMFirenet; MudouCliente: Boolean);
procedure CopiarTransportadora(DM: TDMFirenet);
procedure ConferirNfeAberta(DM: TDMFirenet);


const
  PrefixLog='FIRENET.NFE: ';
  Campos='NFE_CLIENTE, NFE_CODIGO, NFE_DTCADASTRO, NFE_DTEMISSAO, NFE_NOME, NFE_PEDIDOCLIENTE, NFE_STATUS, NFE_VALORTOTAL, NFE_VENDEDOR, VEN_NOME';

implementation
uses Acessos, Funcoes, System.Math, NFe_Util_2G_TLB, ComCtrls, ComObj, Winapi.ActiveX, Data.DB, FireDAC.Comp.Client, NfeComum, NfeImpressao, NfeEmissao, NfeFinalizacao, NfeCancelamento, ZiparDFE, NfeEnvio, AtualizarItens, NfeReferenciadas, NfeAdicoes, NfeGerarBoletos, NfeItensFuncoes;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/nfes', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/nfes','visualizar',   'NF-e','Visualizar');
  RegistrarFuncao('firenet/nfes','atualizar',    'NF-e','Editar');
  RegistrarFuncao('firenet/nfes','inserir',      'NF-e','Incluir');
  RegistrarFuncao('firenet/nfes','excluir',      'NF-e','Excluir');
  RegistrarFuncao('firenet/nfes','inutilizar',   'NF-e','Inutilizar NF-e na SEFAZ');
  RegistrarFuncao('firenet/nfes','atualizarItem','NF-e','Editar item');
  RegistrarFuncao('firenet/nfes','inserirItem',  'NF-e','Incluir item');
  RegistrarFuncao('firenet/nfes','excluirItem',  'NF-e','Excluir item');
  RegistrarFuncao('firenet/nfes','status',       'NF-e','Consultar status do serviço');
  RegistrarFuncao('firenet/nfes','recriarchave', 'NF-e','Recriar chave de acesso');
  RegistrarFuncao('firenet/nfes','movestoque',   'NF-e','Alterar campo movimentação estoque');
  RegistrarFuncao('firenet/nfes','movfinanceiro','NF-e','Alterar campo movimentação financeiro');
  RegistrarFuncao('firenet/nfes','manual',       'NF-e','Alterar cálculos para manual ou automático');
  RegistrarFuncao('firenet/nfes','receber',      'NF-e','Localizar a NF-e no contas a receber');
  RegistrarFuncao('firenet/nfes','estoque',      'NF-e','Localizar a NF-e na movimentação do estoque');
  RegistrarFuncao('firenet/nfes','enviar',       'NF-e','Enviar NF-e para a SEFAZ');
  RegistrarFuncao('firenet/nfes','finalizar',    'NF-e','Finalizar NF-e (estoque e financeiro)');
  RegistrarFuncao('firenet/nfes','cancelar',     'NF-e','Cancelar NF-e na SEFAZ (estorno do estoque e financeiro)');
  RegistrarFuncao('firenet/nfes','cancelardenegada','NF-e','Cancelar NF-e denegada');
  RegistrarFuncao('firenet/nfes','consultar',    'NF-e','Consultar NF-e na SEFAZ');
  RegistrarFuncao('firenet/nfes','protocolo',    'NF-e','Informar protocolo de autorização');
  RegistrarFuncao('firenet/nfes','recriarprocnfe','NF-e','Recriar XML procNFe');
  RegistrarFuncao('firenet/nfes','danfe',        'NF-e','Imprimir DANFE');
  RegistrarFuncao('firenet/nfes','arquivos',     'NF-e','Ver os arquivos XML da NF-e');
  RegistrarFuncao('firenet/nfes','xml',          'NF-e','Baixar arquivo XML da NF-e');
  RegistrarFuncao('firenet/nfes','zip',          'NF-e','Baixar ZIP dos XMLs da NF-e');
  RegistrarFuncao('firenet/nfes','atualizaritens','NF-e','Atualizar campos dos itens');
  RegistrarFuncao('firenet/nfes','referenciadainserir',     'NF-e','Notas referenciadas: incluir');
  RegistrarFuncao('firenet/nfes','referenciadaatualizar',   'NF-e','Notas referenciadas: alterar');
  RegistrarFuncao('firenet/nfes','referenciadaexcluir',     'NF-e','Notas referenciadas: excluir');
  RegistrarFuncao('firenet/nfes','referenciadaexcluirtodas','NF-e','Notas referenciadas: excluir todas');
  RegistrarFuncao('firenet/nfes','adicaoinserir',           'NF-e','Adições da DI do item: incluir');
  RegistrarFuncao('firenet/nfes','adicaoatualizar',         'NF-e','Adições da DI do item: alterar');
  RegistrarFuncao('firenet/nfes','adicaoexcluir',           'NF-e','Adições da DI do item: excluir');
  RegistrarFuncao('firenet/nfes','gerarboletos',            'NF-e','Gerar boletos das contas a receber');
  RegistrarFuncao('firenet/nfes','excluiritens',            'NF-e','Excluir todos os itens');
  RegistrarFuncao('firenet/nfes','reordenaritens',          'NF-e','Reordenar itens');
  RegistrarFuncao('firenet/nfes','email',        'NF-e','Enviar NF-e por e-mail');
  RegistrarFuncao('firenet/nfes','whatsapp',     'NF-e','Enviar NF-e por WhatsApp');
  RegistrarFuncao('firenet/nfes','zipperiodo',   'NF-e','Baixar ZIP dos XMLs do mês (NF-e, NFC-e, NFS-e, CT-e e MDF-e)');
  RegistrarFuncao('firenet/nfes','rel01',        'NF-e','Relatório: NFe por status');
  RegistrarFuncao('firenet/nfes','rel02',        'NF-e','Relatório: NFe ordenado por código');
  RegistrarFuncao('firenet/nfes','rel03',        'NF-e','Relatório: NFe com itens');
  RegistrarFuncao('firenet/nfes','rel04',        'NF-e','Relatório: NFe no período por CFOP');
  RegistrarFuncao('firenet/nfes','rel05',        'NF-e','Relatório: NFe no período por CFOP dos itens');
  RegistrarFuncao('firenet/nfes','rel06',        'NF-e','Relatório: Recibos de NFe');
  RegistrarFuncao('firenet/nfes','rel07',        'NF-e','Relatório: Verificação de numeração');
  RegistrarFuncao('firenet/nfes','rel08',        'NF-e','Relatório: Inutilizações no período');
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

      if Operacao='listar'         then Res.Send( Listar(DM,Req)         ).Status(200) else
      if Operacao='visualizar'     then Res.Send( Visualizar(DM,Req)     ).Status(200) else
      if Operacao='atualizar'      then Res.Send( Atualizar(DM,Req)      ).Status(200) else
      if Operacao='inserir'        then Res.Send( Inserir(DM,Req)        ).Status(200) else
      if Operacao='excluir'        then Res.Send( Excluir(DM,Req)        ).Status(200) else
      if Operacao='parametros'     then Res.Send( Parametros(DM,Req)     ).Status(200) else
      if Operacao='inutilizar'     then Res.Send( NfeCancelamento.Inutilizar(DM,Req,Empresa) ).Status(200) else
      if Operacao='cancelar'       then Res.Send( NfeCancelamento.Cancelar(DM,Req,Empresa)   ).Status(200) else
      if Operacao='cancelardenegada' then Res.Send( NfeCancelamento.CancelarDenegada(DM,Req) ).Status(200) else
      if Operacao='status'         then Res.Send( Status(DM,Req)         ).Status(200) else
      if Operacao='recriarchave'   then Res.Send( RecriarChave(DM,Req)   ).Status(200) else
      if (Operacao='movestoque') or (Operacao='movfinanceiro') or (Operacao='manual') then Res.Send( AlterarCampo(DM,Req,Operacao) ).Status(200) else
      if (Operacao='receber') or (Operacao='estoque') then Res.Send( Movimentos(DM,Req,Operacao) ).Status(200) else
      if Operacao='finalizar'      then Res.Send( NfeFinalizacao.Finalizar(DM,Req)          ).Status(200) else
      if Operacao='enviar'         then Res.Send( NfeEmissao.Enviar(DM,Req,Empresa)         ).Status(200) else
      if Operacao='consultar'      then Res.Send( NfeEmissao.Consultar(DM,Req)              ).Status(200) else
      if Operacao='protocolo'      then Res.Send( NfeEmissao.InformarProtocolo(DM,Req)      ).Status(200) else
      if Operacao='recriarprocnfe' then Res.Send( NfeEmissao.RecriarProcNFe(DM,Req,Empresa) ).Status(200) else
      if Operacao='danfe'          then Res.Send( NfeImpressao.Danfe(DM,Req)              ).Status(200) else
      if Operacao='arquivos'       then Res.Send( NfeImpressao.Arquivos(DM,Req,Empresa)   ).Status(200) else
      if Operacao='xml'            then Res.Send( NfeImpressao.ArquivoXML(DM,Req,Empresa) ).Status(200) else
      if Operacao='zip'            then Res.Send( NfeImpressao.ZipNfe(DM,Req,Empresa)     ).Status(200) else
      if Operacao='atualizaritens' then Res.Send( AtualizarItens.AtualizarItensNfe(DM,Req,Visualizar) ).Status(200) else
      if Operacao='email'          then Res.Send( NfeEnvio.Email(DM,Req,Empresa) ).Status(200) else
      if Operacao='whatsapp'       then Res.Send( NfeEnvio.MensagemWhatsApp(DM,Req,Empresa) ).Status(200) else
      if Operacao='zipperiodo'     then Res.Send( ZiparDFE.ZipPeriodo(Req,Empresa) ).Status(200) else
      if NumeroRelatorio(Operacao)>0 then Res.Send( NfeImpressao.Relatorio(DM,Req,NumeroRelatorio(Operacao)) ).Status(200) else

      if Operacao='boletosreceber' then Res.Send( NfeGerarBoletos.BoletosReceber(DM,Req) ).Status(200) else
      if Operacao='gerarboletos'   then Res.Send( NfeGerarBoletos.GerarBoletos(DM,Req)   ).Status(200) else
      if (Operacao='excluiritens') or (Operacao='reordenaritens') then Res.Send( NfeItensFuncoes.FuncoesItens(DM,Req,Operacao) ).Status(200) else
      if Operacao.StartsWith('referenciada') then Res.Send( NfeReferenciadas.Referenciadas(DM,Req,Operacao) ).Status(200) else
      if (Operacao='adicoes') or Operacao.StartsWith('adicao') then Res.Send( NfeAdicoes.Adicoes(DM,Req,Operacao) ).Status(200) else

      if Operacao='visualizarItem' then Res.Send( VisualizarItem(DM,Req) ).Status(200) else
      if Operacao='atualizarItem'  then Res.Send( AtualizarItem(DM,Req)  ).Status(200) else
      if Operacao='inserirItem'    then Res.Send( InserirItem(DM,Req)    ).Status(200) else
      if Operacao='excluirItem'    then Res.Send( ExcluirItem(DM,Req)    ).Status(200) else
      if Operacao='regrafiscal'    then Res.Send( RegraFiscalItem(DM,Req) ).Status(200) else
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
  Pagina, Registros, Skip, NFE_CLIENTE, NFE_CODIGO: Integer;
  Where, NFE_NOME, NFE_PEDIDOCLIENTE, NFE_STATUS: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
  DataInicial, DataFinal: TDate;
begin
  try
    Pagina           :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    NFE_CLIENTE      :=Req.ContentFields.Field('NFE_CLIENTE').AsInteger;
    NFE_CODIGO       :=Req.ContentFields.Field('NFE_CODIGO').AsInteger;
    NFE_NOME         :=San(Req.ContentFields.Field('NFE_NOME').AsString);
    NFE_PEDIDOCLIENTE:=San(Req.ContentFields.Field('NFE_PEDIDOCLIENTE').AsString);
    NFE_STATUS       :=San(Req.ContentFields.Field('NFE_STATUS').AsString);
    DataInicial      :=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal        :=Req.ContentFields.Field('datafinal').AsDate;

    Where:=' (NFE_DTCADASTRO between :datainicial and :datafinal)';
    if NFE_CODIGO<>0         then Where:=Where+' and NFE_CODIGO='+NFE_CODIGO.ToString;
    if NFE_CLIENTE<>0        then Where:=Where+' and NFE_CLIENTE='+NFE_CLIENTE.ToString;
    if NFE_NOME<>''          then Where:=Where+' and CLI_NOME like '+QuotedStr(NFE_NOME+'%');
    if NFE_PEDIDOCLIENTE<>'' then Where:=Where+' and NFE_PEDIDOCLIENTE like '+QuotedStr(NFE_PEDIDOCLIENTE+'%');
    if NFE_STATUS<>'T'       then Where:=Where+' and NFE_STATUS='+QuotedStr(NFE_STATUS);

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+NFE_CODIGO.ToString+', STATUS: '+NFE_STATUS+', NOME: '+NFE_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from NFE '+
      'left join CLIENTES on NFE_CLIENTE=CLI_CODIGO '+
      'left join VENDEDORES on NFE_VENDEDOR=VEN_CODIGO '+
      'where '+Where+' order by NFE_CODIGO desc, NFE_NOME');
    DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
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
      FormMain.Logar(PrefixLog+'(listar) '+ex.Message);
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
  Itens: TJSONArray;
  NFE_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+NFE_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBNfe.ToJSONObject;

    DM.TBNfeItens.Open;
    Itens:=DM.TBNfeItens.ToJSONArray;
    NfeAdicoes.ContarAdicoes(DM,NFE_CODIGO,Itens); //ADICOES em cada item.

    Registro.AddPair('ITENS',Itens);
    Registro.AddPair('REFERENCIADAS',NfeReferenciadas.ListaReferenciadas(DM));

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    DM.TBNfeItens.Close;
    DM.TBNfe.Close;

    Result:=Retorno;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(visualizar) '+ex.Message);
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
  NFE_CODIGO, RepresentanteAnterior, VendedorAnterior, ClienteAnterior, ModeloAnterior, SerieAnterior: Integer;
  EmissaoAnterior: TDate;
  TipoEmissaoAnterior: String;
  NFE_DESCRICAO, NFE_STATUS, NFE_TIPO: String;
  NFE_VALOR: Extended;
begin
  Usuario:=nil;
  try
    NFE_CODIGO:=Req.ContentFields.Field('NFE_CODIGO').AsInteger;

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+NFE_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    ConferirNfeAberta(DM);

    DM.TBNfe.Edit;
    RepresentanteAnterior:=DM.TBNfeNFE_REPRESENTANTE.Value;
    ClienteAnterior:=DM.TBNfeNFE_CLIENTE.Value;
    ModeloAnterior:=DM.TBNfeNFE_MODELO.Value;
    SerieAnterior:=DM.TBNfeNFE_SERIE.Value;
    EmissaoAnterior:=DM.TBNfeNFE_DTEMISSAO.Value;
    TipoEmissaoAnterior:=DM.TBNfeNFE_TIPOEMISSAO.Value;
    VendedorAnterior:=DM.TBNfeNFE_VENDEDOR.Value;
    //DM.TBNfeNFE_ALIQICMSCREDSN.Value     :=
    DM.TBNfeNFE_BAIRRO.Value             :=San(Req.ContentFields.Field('NFE_BAIRRO').AsString);
    //DM.TBNfeNFE_BAIXADATA.Value          :=
    //DM.TBNfeNFE_BAIXAPOR.Value           :=
    //DM.TBNfeNFE_BASECOFINS.Value         :=
    //DM.TBNfeNFE_BASECOFINSST.Value       :=
    //DM.TBNfeNFE_BASEICMS.Value           :=
    //DM.TBNfeNFE_BASEICMSST.Value         :=
    //DM.TBNfeNFE_BASEII.Value             :=
    //DM.TBNfeNFE_BASEIPI.Value            :=
    //DM.TBNfeNFE_BASEISS.Value            :=
    //DM.TBNfeNFE_BASEPIS.Value            :=
    //DM.TBNfeNFE_BASEPISST.Value          :=
    DM.TBNfeNFE_CEP.Value                :=FormatarCEP(Req.ContentFields.Field('NFE_CEP').AsString);
    DM.TBNfeNFE_CFOP.Value               :=Req.ContentFields.Field('NFE_CFOP').AsInteger;
    DM.TBNfeNFE_CFOPDESC.Value           :=San(Req.ContentFields.Field('NFE_CFOPDESC').AsString,0);
    DM.TBNfeNFE_CIDADE.Value             :=San(Req.ContentFields.Field('NFE_CIDADE').AsString);
    DM.TBNfeNFE_CIDADECODIGO.Value       :=Req.ContentFields.Field('NFE_CIDADECODIGO').AsInteger;
    DM.TBNfeNFE_CLIENTE.Value            :=Req.ContentFields.Field('NFE_CLIENTE').AsInteger;
    DM.TBNfeNFE_CNPJ.Value               :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_CNPJ').AsString);
    //DM.TBNfeNFE_CODIGO.Value             :=
    //DM.TBNfeNFE_CODIMPORTACAO.Value      :=
    //DM.TBNfeNFE_COMISSAO.Value           :=
    //DM.TBNfeNFE_COMISSAOPOR.Value        :=
    DM.TBNfeNFE_COMPLEMENTO.Value        :=San(Req.ContentFields.Field('NFE_COMPLEMENTO').AsString);
    DM.TBNfeNFE_CONDICAO.Value           :=Req.ContentFields.Field('NFE_CONDICAO').AsInteger;
    //DM.TBNfeNFE_CONDICAOMEMO.Value       :=
    //DM.TBNfeNFE_CONFERIDO.Value          :=
    //DM.TBNfeNFE_CONFERIDODATA.Value      :=
    //DM.TBNfeNFE_CONFERIDOPOR.Value       :=
    DM.TBNfeNFE_CONTATO.Value            :=San(Req.ContentFields.Field('NFE_CONTATO').AsString,0);
    DM.TBNfeNFE_CPF.Value                :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_CPF').AsString);
    //DM.TBNfeNFE_CUSTOTOTAL.Value         :=
    //DM.TBNfeNFE_DESCPORC.Value           :=
    //DM.TBNfeNFE_DESCPORCCLIENTE.Value    :=
    //DM.TBNfeNFE_DESCPORCCONDICAO.Value   :=
    //DM.TBNfeNFE_DESCVALOR.Value          :=
    DM.TBNfeNFE_DESTACARIMPOSTOS.Value   :=Trim(Req.ContentFields.Field('NFE_DESTACARIMPOSTOS').AsString);
    DM.TBNfeNFE_DIAPREFERENCIAL.Value    :=Req.ContentFields.Field('NFE_DIAPREFERENCIAL').AsInteger;
    DM.TBNfeNFE_DTATUALIZACAO.Value      :=Date;
    //DM.TBNfeNFE_DTCADASTRO.Value         :=
    //DM.TBNfeNFE_DTEMISSAO.Value          :=
    DM.TBNfeNFE_DTPRESTSERVICO           :=SetData(DM.TBNfeNFE_DTPRESTSERVICO,Req.ContentFields.Field('NFE_DTPRESTSERVICO').AsString);
    DM.TBNfeNFE_DTSAIDA                  :=SetData(DM.TBNfeNFE_DTSAIDA,Req.ContentFields.Field('NFE_DTSAIDA').AsString);
    DM.TBNfeNFE_ENDERECO.Value           :=San(Req.ContentFields.Field('NFE_ENDERECO').AsString);
    //DM.TBNfeNFE_ENTRADASAIDA.Value       :=
    //DM.TBNfeNFE_ENTREGUE.Value           :=
    DM.TBNfeNFE_ESPECIE.Value            :=San(Req.ContentFields.Field('NFE_ESPECIE').AsString);
    DM.TBNfeNFE_ESTADO.Value             :=San(Req.ContentFields.Field('NFE_ESTADO').AsString);
    DM.TBNfeNFE_ESTADOCODIGO.Value       :=Req.ContentFields.Field('NFE_ESTADOCODIGO').AsInteger;
    DM.TBNfeNFE_EXLOCAL.Value            :=San(Req.ContentFields.Field('NFE_EXLOCAL').AsString);
    DM.TBNfeNFE_EXPEDIDOPOR.Value        :=Req.ContentFields.Field('NFE_EXPEDIDOPOR').AsInteger;
    DM.TBNfeNFE_EXUFSAIDA.Value          :=San(Req.ContentFields.Field('NFE_EXUFSAIDA').AsString);
    DM.TBNfeNFE_FONE1.Value              :=FormatarFone(Req.ContentFields.Field('NFE_FONE1').AsString);
    DM.TBNfeNFE_FORMAPAGTO.Value         :=Trim(Req.ContentFields.Field('NFE_FORMAPAGTO').AsString);
    DM.TBNfeNFE_FRETE.Value              :=Trim(Req.ContentFields.Field('NFE_FRETE').AsString);
    DM.TBNfeNFE_GOVERNAMENTAL.Value      :=Trim(Req.ContentFields.Field('NFE_GOVERNAMENTAL').AsString);
    if DM.TBNfeNFE_GOVERNAMENTAL.Value='' then DM.TBNfeNFE_GOVERNAMENTAL.Value:='0 - NENHUM';
    DM.TBNfeNFE_GOVERNAMENTALALIQRED.Value:=Req.ContentFields.Field('NFE_GOVERNAMENTALALIQRED').AsFloat;
    DM.TBNfeNFE_GOVERNAMENTALOP.Value    :=Trim(Req.ContentFields.Field('NFE_GOVERNAMENTALOP').AsString);
    if DM.TBNfeNFE_GOVERNAMENTALOP.Value='' then DM.TBNfeNFE_GOVERNAMENTALOP.Value:='0 - NENHUM';
    DM.TBNfeNFE_HRATUALIZACAO.Value      :=Time;
    //DM.TBNfeNFE_HRCADASTRO.Value         :=
    DM.TBNfeNFE_IDESTRANGEIRO.Value      :=San(Req.ContentFields.Field('NFE_IDESTRANGEIRO').AsString);
    DM.TBNfeNFE_IE.Value                 :=San(Req.ContentFields.Field('NFE_IE').AsString);
    DM.TBNfeNFE_INFOADICFISCO.Value      :=San(Req.ContentFields.Field('NFE_INFOADICFISCO').AsString,0);
    DM.TBNfeNFE_INFOCOMPLEMENTAR.Value   :=San(Req.ContentFields.Field('NFE_INFOCOMPLEMENTAR').AsString,0);
    DM.TBNfeNFE_LACRES.Value             :=San(Req.ContentFields.Field('NFE_LACRES').AsString,0);
    //DM.TBNfeNFE_LUCROPORC.Value          :=
    //DM.TBNfeNFE_LUCROVALOR.Value         :=
    //DM.TBNfeNFE_MANUAL.Value             :=
    DM.TBNfeNFE_MARCA.Value              :=San(Req.ContentFields.Field('NFE_MARCA').AsString);
    //DM.TBNfeNFE_MOVIMENTAESTOQUE.Value   :=
    //DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value:=
    //DM.TBNfeNFE_NFE.Value                :=
    DM.TBNfeNFE_NOME.Value               :=San(Req.ContentFields.Field('NFE_NOME').AsString,0);
    //DM.TBNfeNFE_NOTA.Value               :=
    DM.TBNfeNFE_NOTACREDITO.Value        :=Trim(Req.ContentFields.Field('NFE_NOTACREDITO').AsString);
    if DM.TBNfeNFE_NOTACREDITO.Value='' then DM.TBNfeNFE_NOTACREDITO.Value:='00 - NENHUM';
    DM.TBNfeNFE_NOTADEBITO.Value         :=Trim(Req.ContentFields.Field('NFE_NOTADEBITO').AsString);
    if DM.TBNfeNFE_NOTADEBITO.Value='' then DM.TBNfeNFE_NOTADEBITO.Value:='00 - NENHUM';
    DM.TBNfeNFE_NUMERO.Value             :=San(Req.ContentFields.Field('NFE_NUMERO').AsString);
    DM.TBNfeNFE_OBSERVACOES.Value        :=San(Req.ContentFields.Field('NFE_OBSERVACOES').AsString,0);
    DM.TBNfeNFE_PAIS.Value               :=San(Req.ContentFields.Field('NFE_PAIS').AsString);
    DM.TBNfeNFE_PAISCODIGO.Value         :=Req.ContentFields.Field('NFE_PAISCODIGO').AsInteger;
    DM.TBNfeNFE_PEDIDOCLIENTE.Value      :=San(Req.ContentFields.Field('NFE_PEDIDOCLIENTE').AsString,0);
    DM.TBNfeNFE_PESOBRUTO.Value          :=Req.ContentFields.Field('NFE_PESOBRUTO').AsFloat;
    DM.TBNfeNFE_PESOLIQ.Value            :=Req.ContentFields.Field('NFE_PESOLIQ').AsFloat;
    DM.TBNfeNFE_REBOQUEPLACA.Value       :=San(Req.ContentFields.Field('NFE_REBOQUEPLACA').AsString);
    DM.TBNfeNFE_REBOQUEPLACAUF.Value     :=San(Req.ContentFields.Field('NFE_REBOQUEPLACAUF').AsString);
    DM.TBNfeNFE_REBOQUERNTC.Value        :=San(Req.ContentFields.Field('NFE_REBOQUERNTC').AsString);
    DM.TBNfeNFE_RG.Value                 :=San(Req.ContentFields.Field('NFE_RG').AsString);
    //DM.TBNfeNFE_SEQUENCIAITEM.Value      :=
    //DM.TBNfeNFE_STATUS.Value             :=
    DM.TBNfeNFE_SUFRAMA.Value            :=San(Req.ContentFields.Field('NFE_SUFRAMA').AsString);
    //DM.TBNfeNFE_TABELAPRECO.Value        :=
    DM.TBNfeNFE_TIPOATENDIMENTO.Value    :=Trim(Req.ContentFields.Field('NFE_TIPOATENDIMENTO').AsString);
    DM.TBNfeNFE_TIPOCONSUMIDOR.Value     :=Trim(Req.ContentFields.Field('NFE_TIPOCONSUMIDOR').AsString);
    DM.TBNfeNFE_TIPOOPERACAO.Value       :=Trim(Req.ContentFields.Field('NFE_TIPOOPERACAO').AsString);
    //DM.TBNfeNFE_TOTALADUANA.Value        :=
    //DM.TBNfeNFE_TOTALBRUTO.Value         :=
    //DM.TBNfeNFE_TOTALCOFINS.Value        :=
    //DM.TBNfeNFE_TOTALCOFINSST.Value      :=
    //DM.TBNfeNFE_TOTALCOMISSAO.Value      :=
    //DM.TBNfeNFE_TOTALFCP.Value           :=
    //DM.TBNfeNFE_TOTALFCPST.Value         :=
    //DM.TBNfeNFE_TOTALICMS.Value          :=
    //DM.TBNfeNFE_TOTALICMSCREDSN.Value    :=
    //DM.TBNfeNFE_TOTALICMSST.Value        :=
    //DM.TBNfeNFE_TOTALICMSUFDEST.Value    :=
    //DM.TBNfeNFE_TOTALICMSUFREMET.Value   :=
    //DM.TBNfeNFE_TOTALII.Value            :=
    //DM.TBNfeNFE_TOTALIOF.Value           :=
    //DM.TBNfeNFE_TOTALIPI.Value           :=
    //DM.TBNfeNFE_TOTALISS.Value           :=
    //DM.TBNfeNFE_TOTALISSDEDUCAO.Value    :=
    //DM.TBNfeNFE_TOTALISSDESCCOND.Value   :=
    //DM.TBNfeNFE_TOTALISSDESCINCOND.Value :=
    //DM.TBNfeNFE_TOTALISSOUTROS.Value     :=
    //DM.TBNfeNFE_TOTALISSRETENCAO.Value   :=
    //DM.TBNfeNFE_TOTALITENS.Value         :=
    //DM.TBNfeNFE_TOTALPIS.Value           :=
    //DM.TBNfeNFE_TOTALPISST.Value         :=
    //DM.TBNfeNFE_TOTALPRODUTOS.Value      :=
    //DM.TBNfeNFE_TOTALSERVICOS.Value      :=
    //DM.TBNfeNFE_TOTALTRIBUTOS.Value      :=
    //DM.TBNfeNFE_TOTALTRIBUTOSEST.Value   :=
    //DM.TBNfeNFE_TOTALTRIBUTOSFED.Value   :=
    //DM.TBNfeNFE_TOTALTRIBUTOSIMP.Value   :=
    //DM.TBNfeNFE_TOTALTRIBUTOSMUN.Value   :=
    DM.TBNfeNFE_TRANSPCIDADE.Value       :=San(Req.ContentFields.Field('NFE_TRANSPCIDADE').AsString);
    DM.TBNfeNFE_TRANSPCNPJ.Value         :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_TRANSPCNPJ').AsString);
    DM.TBNfeNFE_TRANSPCPF.Value          :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_TRANSPCPF').AsString);
    DM.TBNfeNFE_TRANSPEMAIL.Value        :=San(Req.ContentFields.Field('NFE_TRANSPEMAIL').AsString);
    DM.TBNfeNFE_TRANSPENDERECO.Value     :=San(Req.ContentFields.Field('NFE_TRANSPENDERECO').AsString);
    DM.TBNfeNFE_TRANSPESTADO.Value       :=San(Req.ContentFields.Field('NFE_TRANSPESTADO').AsString);
    DM.TBNfeNFE_TRANSPFONE.Value         :=FormatarFone(Req.ContentFields.Field('NFE_TRANSPFONE').AsString);
    DM.TBNfeNFE_TRANSPIE.Value           :=San(Req.ContentFields.Field('NFE_TRANSPIE').AsString);
    DM.TBNfeNFE_TRANSPNOME.Value         :=San(Req.ContentFields.Field('NFE_TRANSPNOME').AsString);
    DM.TBNfeNFE_TRANSPORTADORA.Value     :=Req.ContentFields.Field('NFE_TRANSPORTADORA').AsInteger;
    DM.TBNfeNFE_USUARIO.Value            :=Usuario.GetValue<String>('USU_APELIDO');
    //DM.TBNfeNFE_VALORDESPACES.Value      :=
    //DM.TBNfeNFE_VALORFRETE.Value         :=
    //DM.TBNfeNFE_VALORSEGURO.Value        :=
    //DM.TBNfeNFE_VALORTOTAL.Value         :=
    DM.TBNfeNFE_VEICULOPLACA.Value       :=San(Req.ContentFields.Field('NFE_VEICULOPLACA').AsString);
    DM.TBNfeNFE_VEICULOPLACAUF.Value     :=San(Req.ContentFields.Field('NFE_VEICULOPLACAUF').AsString);
    DM.TBNfeNFE_VEICULORNTC.Value        :=San(Req.ContentFields.Field('NFE_VEICULORNTC').AsString);
    DM.TBNfeNFE_VENDEDOR.Value           :=Req.ContentFields.Field('NFE_VENDEDOR').AsInteger;
    //DM.TBNfeNFE_VIAINTERNET.Value        :=
    //DM.TBNfeNFE_VIAINTERNETSTATUS.Value  :=
    DM.TBNfeNFE_VOLUMES.Value            :=Req.ContentFields.Field('NFE_VOLUMES').AsInteger;
    DM.TBNfeNFE_VOLUMESNUM.Value         :=San(Req.ContentFields.Field('NFE_VOLUMESNUM').AsString);
    //campos novos da capa e destinatario/transportadora do cadastro.
    LerCamposEmissao(DM,Req,False);
    CopiarCliente(DM,DM.TBNfeNFE_CLIENTE.Value<>ClienteAnterior);
    CopiarTransportadora(DM);
    //a chave de acesso usa o ano e o mes da emissao, o modelo, a serie e o tipo de emissao: recria se mudaram (nota sem protocolo).
    if (Trim(DM.TBNfeNFE_PROTOCOLO.Value)='') and
       ((Trim(DM.TBNfeNFE_CHAVEACESSO.Value)='') or
        (FormatDateTime('yymm',DM.TBNfeNFE_DTEMISSAO.Value)<>FormatDateTime('yymm',EmissaoAnterior)) or
        (DM.TBNfeNFE_MODELO.Value<>ModeloAnterior) or (DM.TBNfeNFE_SERIE.Value<>SerieAnterior) or
        (Copy(DM.TBNfeNFE_TIPOEMISSAO.Value,1,1)<>Copy(TipoEmissaoAnterior,1,1))) then
    CriarChaveNfe(DM);
    //representante digitado no Angus; vazio mantem o atual.
    if SoNumeros(Req.ContentFields.Field('NFE_REPRESENTANTE').AsString)>0 then
    DM.TBNfeNFE_REPRESENTANTE.Value:=SoNumeros(Req.ContentFields.Field('NFE_REPRESENTANTE').AsString);
    //comissao do vendedor e do representante: so quando eles mudam ou ainda nao tem.
    if (DM.TBNfeNFE_VENDEDOR.Value<>VendedorAnterior) or DM.TBNfeNFE_COMISSAO.IsNull then
    DM.TBNfeNFE_COMISSAO.AsExtended:=GetComissaoVendedor(DM,DM.TBNfeNFE_VENDEDOR.Value);
    if (DM.TBNfeNFE_REPRESENTANTE.Value<>RepresentanteAnterior) or DM.TBNfeNFE_COMISSAOREP.IsNull then
    DM.TBNfeNFE_COMISSAOREP.AsExtended:=GetComissaoVendedor(DM,DM.TBNfeNFE_REPRESENTANTE.Value);
    DM.TBNfe.Post;

    Registro:=DM.TBNfe.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atualizar) '+ex.Message);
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
  NFE_CFOP, NFE_CLIENTE, NFE_EXPEDIDOPOR, NFE_VENDEDOR: Integer;
  NFE_VALOR: Extended;
begin
  Usuario:=nil;
  try
    NFE_CFOP:=Req.ContentFields.Field('NFE_CFOP').AsInteger;
    NFE_CLIENTE:=Req.ContentFields.Field('NFE_CLIENTE').AsInteger;
    NFE_EXPEDIDOPOR:=Req.ContentFields.Field('NFE_EXPEDIDOPOR').AsInteger;
    NFE_VENDEDOR:=Req.ContentFields.Field('NFE_VENDEDOR').AsInteger;

    Obrigatorio(NFE_CFOP.ToString,'Natureza Operação','0');
    Obrigatorio(NFE_CLIENTE.ToString,'Cliente','0');
    Obrigatorio(NFE_EXPEDIDOPOR.ToString,'Expedido Por','0');
    Obrigatorio(NFE_VENDEDOR.ToString,'Vendedor','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBNfe.Open;
    DM.TBNfe.Insert;
    //DM.TBNfeNFE_ALIQICMSCREDSN.Value     :=
    DM.TBNfeNFE_BAIRRO.Value             :=San(Req.ContentFields.Field('NFE_BAIRRO').AsString);
    //DM.TBNfeNFE_BAIXADATA.Value          :=
    //DM.TBNfeNFE_BAIXAPOR.Value           :=
    //DM.TBNfeNFE_BASECOFINS.Value         :=
    //DM.TBNfeNFE_BASECOFINSST.Value       :=
    //DM.TBNfeNFE_BASEICMS.Value           :=
    //DM.TBNfeNFE_BASEICMSST.Value         :=
    //DM.TBNfeNFE_BASEII.Value             :=
    //DM.TBNfeNFE_BASEIPI.Value            :=
    //DM.TBNfeNFE_BASEISS.Value            :=
    //DM.TBNfeNFE_BASEPIS.Value            :=
    //DM.TBNfeNFE_BASEPISST.Value          :=
    DM.TBNfeNFE_CEP.Value                :=FormatarCEP(Req.ContentFields.Field('NFE_CEP').AsString);
    DM.TBNfeNFE_CFOP.Value               :=Req.ContentFields.Field('NFE_CFOP').AsInteger;
    DM.TBNfeNFE_CFOPDESC.Value           :=San(Req.ContentFields.Field('NFE_CFOPDESC').AsString,0);
    DM.TBNfeNFE_CIDADE.Value             :=San(Req.ContentFields.Field('NFE_CIDADE').AsString);
    DM.TBNfeNFE_CIDADECODIGO.Value       :=Req.ContentFields.Field('NFE_CIDADECODIGO').AsInteger;
    DM.TBNfeNFE_CLIENTE.Value            :=Req.ContentFields.Field('NFE_CLIENTE').AsInteger;
    DM.TBNfeNFE_CNPJ.Value               :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_CNPJ').AsString);
    //DM.TBNfeNFE_CODIGO.Value             :=
    //DM.TBNfeNFE_CODIMPORTACAO.Value      :=
    //DM.TBNfeNFE_COMISSAO.Value           :=
    //DM.TBNfeNFE_COMISSAOPOR.Value        :=
    DM.TBNfeNFE_COMPLEMENTO.Value        :=San(Req.ContentFields.Field('NFE_COMPLEMENTO').AsString);
    DM.TBNfeNFE_CONDICAO.Value           :=Req.ContentFields.Field('NFE_CONDICAO').AsInteger;
    //DM.TBNfeNFE_CONDICAOMEMO.Value       :=
    //DM.TBNfeNFE_CONFERIDO.Value          :=
    //DM.TBNfeNFE_CONFERIDODATA.Value      :=
    //DM.TBNfeNFE_CONFERIDOPOR.Value       :=
    DM.TBNfeNFE_CONTATO.Value            :=San(Req.ContentFields.Field('NFE_CONTATO').AsString,0);
    DM.TBNfeNFE_CPF.Value                :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_CPF').AsString);
    //DM.TBNfeNFE_CUSTOTOTAL.Value         :=
    //DM.TBNfeNFE_DESCPORC.Value           :=
    //DM.TBNfeNFE_DESCPORCCLIENTE.Value    :=
    //DM.TBNfeNFE_DESCPORCCONDICAO.Value   :=
    //DM.TBNfeNFE_DESCVALOR.Value          :=
    DM.TBNfeNFE_DESTACARIMPOSTOS.Value   :=Trim(Req.ContentFields.Field('NFE_DESTACARIMPOSTOS').AsString);
    DM.TBNfeNFE_DIAPREFERENCIAL.Value    :=Req.ContentFields.Field('NFE_DIAPREFERENCIAL').AsInteger;
    DM.TBNfeNFE_DTATUALIZACAO.Value      :=Date;
    //DM.TBNfeNFE_DTCADASTRO.Value         :=
    //DM.TBNfeNFE_DTEMISSAO.Value          :=
    DM.TBNfeNFE_DTPRESTSERVICO           :=SetData(DM.TBNfeNFE_DTPRESTSERVICO,Req.ContentFields.Field('NFE_DTPRESTSERVICO').AsString);
    DM.TBNfeNFE_DTSAIDA                  :=SetData(DM.TBNfeNFE_DTSAIDA,Req.ContentFields.Field('NFE_DTSAIDA').AsString);
    DM.TBNfeNFE_ENDERECO.Value           :=San(Req.ContentFields.Field('NFE_ENDERECO').AsString);
    //DM.TBNfeNFE_ENTRADASAIDA.Value       :=
    //DM.TBNfeNFE_ENTREGUE.Value           :=
    DM.TBNfeNFE_ESPECIE.Value            :=San(Req.ContentFields.Field('NFE_ESPECIE').AsString);
    DM.TBNfeNFE_ESTADO.Value             :=San(Req.ContentFields.Field('NFE_ESTADO').AsString);
    DM.TBNfeNFE_ESTADOCODIGO.Value       :=Req.ContentFields.Field('NFE_ESTADOCODIGO').AsInteger;
    DM.TBNfeNFE_EXLOCAL.Value            :=San(Req.ContentFields.Field('NFE_EXLOCAL').AsString);
    DM.TBNfeNFE_EXPEDIDOPOR.Value        :=Req.ContentFields.Field('NFE_EXPEDIDOPOR').AsInteger;
    DM.TBNfeNFE_EXUFSAIDA.Value          :=San(Req.ContentFields.Field('NFE_EXUFSAIDA').AsString);
    DM.TBNfeNFE_FONE1.Value              :=FormatarFone(Req.ContentFields.Field('NFE_FONE1').AsString);
    DM.TBNfeNFE_FORMAPAGTO.Value         :=Trim(Req.ContentFields.Field('NFE_FORMAPAGTO').AsString);
    if Trim(Req.ContentFields.Field('NFE_FRETE').AsString)<>'' then
    DM.TBNfeNFE_FRETE.Value              :=Trim(Req.ContentFields.Field('NFE_FRETE').AsString);
    DM.TBNfeNFE_GOVERNAMENTAL.Value      :=Trim(Req.ContentFields.Field('NFE_GOVERNAMENTAL').AsString);
    if DM.TBNfeNFE_GOVERNAMENTAL.Value='' then DM.TBNfeNFE_GOVERNAMENTAL.Value:='0 - NENHUM';
    DM.TBNfeNFE_GOVERNAMENTALALIQRED.Value:=Req.ContentFields.Field('NFE_GOVERNAMENTALALIQRED').AsFloat;
    DM.TBNfeNFE_GOVERNAMENTALOP.Value    :=Trim(Req.ContentFields.Field('NFE_GOVERNAMENTALOP').AsString);
    if DM.TBNfeNFE_GOVERNAMENTALOP.Value='' then DM.TBNfeNFE_GOVERNAMENTALOP.Value:='0 - NENHUM';
    DM.TBNfeNFE_HRATUALIZACAO.Value      :=Time;
    //DM.TBNfeNFE_HRCADASTRO.Value         :=
    DM.TBNfeNFE_IDESTRANGEIRO.Value      :=San(Req.ContentFields.Field('NFE_IDESTRANGEIRO').AsString);
    DM.TBNfeNFE_IE.Value                 :=San(Req.ContentFields.Field('NFE_IE').AsString);
    DM.TBNfeNFE_INFOADICFISCO.Value      :=San(Req.ContentFields.Field('NFE_INFOADICFISCO').AsString,0);
    DM.TBNfeNFE_INFOCOMPLEMENTAR.Value   :=San(Req.ContentFields.Field('NFE_INFOCOMPLEMENTAR').AsString,0);
    DM.TBNfeNFE_LACRES.Value             :=San(Req.ContentFields.Field('NFE_LACRES').AsString,0);
    //DM.TBNfeNFE_LUCROPORC.Value          :=
    //DM.TBNfeNFE_LUCROVALOR.Value         :=
    //DM.TBNfeNFE_MANUAL.Value             :=
    DM.TBNfeNFE_MARCA.Value              :=San(Req.ContentFields.Field('NFE_MARCA').AsString);
    //DM.TBNfeNFE_MOVIMENTAESTOQUE.Value   :=
    //DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value:=
    //DM.TBNfeNFE_NFE.Value                :=
    DM.TBNfeNFE_NOME.Value               :=San(Req.ContentFields.Field('NFE_NOME').AsString,0);
    //DM.TBNfeNFE_NOTA.Value               :=
    DM.TBNfeNFE_NOTACREDITO.Value        :=Trim(Req.ContentFields.Field('NFE_NOTACREDITO').AsString);
    if DM.TBNfeNFE_NOTACREDITO.Value='' then DM.TBNfeNFE_NOTACREDITO.Value:='00 - NENHUM';
    DM.TBNfeNFE_NOTADEBITO.Value         :=Trim(Req.ContentFields.Field('NFE_NOTADEBITO').AsString);
    if DM.TBNfeNFE_NOTADEBITO.Value='' then DM.TBNfeNFE_NOTADEBITO.Value:='00 - NENHUM';
    DM.TBNfeNFE_NUMERO.Value             :=San(Req.ContentFields.Field('NFE_NUMERO').AsString);
    DM.TBNfeNFE_OBSERVACOES.Value        :=San(Req.ContentFields.Field('NFE_OBSERVACOES').AsString,0);
    DM.TBNfeNFE_PAIS.Value               :=San(Req.ContentFields.Field('NFE_PAIS').AsString);
    DM.TBNfeNFE_PAISCODIGO.Value         :=Req.ContentFields.Field('NFE_PAISCODIGO').AsInteger;
    DM.TBNfeNFE_PEDIDOCLIENTE.Value      :=San(Req.ContentFields.Field('NFE_PEDIDOCLIENTE').AsString,0);
    DM.TBNfeNFE_PESOBRUTO.Value          :=Req.ContentFields.Field('NFE_PESOBRUTO').AsFloat;
    DM.TBNfeNFE_PESOLIQ.Value            :=Req.ContentFields.Field('NFE_PESOLIQ').AsFloat;
    DM.TBNfeNFE_REBOQUEPLACA.Value       :=San(Req.ContentFields.Field('NFE_REBOQUEPLACA').AsString);
    DM.TBNfeNFE_REBOQUEPLACAUF.Value     :=San(Req.ContentFields.Field('NFE_REBOQUEPLACAUF').AsString);
    DM.TBNfeNFE_REBOQUERNTC.Value        :=San(Req.ContentFields.Field('NFE_REBOQUERNTC').AsString);
    DM.TBNfeNFE_RG.Value                 :=San(Req.ContentFields.Field('NFE_RG').AsString);
    //DM.TBNfeNFE_SEQUENCIAITEM.Value      :=
    //DM.TBNfeNFE_STATUS.Value             :=
    DM.TBNfeNFE_SUFRAMA.Value            :=San(Req.ContentFields.Field('NFE_SUFRAMA').AsString);
    //DM.TBNfeNFE_TABELAPRECO.Value        :=
    if Trim(Req.ContentFields.Field('NFE_TIPOATENDIMENTO').AsString)<>'' then
    DM.TBNfeNFE_TIPOATENDIMENTO.Value    :=Trim(Req.ContentFields.Field('NFE_TIPOATENDIMENTO').AsString);
    if Trim(Req.ContentFields.Field('NFE_TIPOCONSUMIDOR').AsString)<>'' then
    DM.TBNfeNFE_TIPOCONSUMIDOR.Value     :=Trim(Req.ContentFields.Field('NFE_TIPOCONSUMIDOR').AsString);
    if Trim(Req.ContentFields.Field('NFE_TIPOOPERACAO').AsString)<>'' then
    DM.TBNfeNFE_TIPOOPERACAO.Value       :=Trim(Req.ContentFields.Field('NFE_TIPOOPERACAO').AsString);
    //DM.TBNfeNFE_TOTALADUANA.Value        :=
    //DM.TBNfeNFE_TOTALBRUTO.Value         :=
    //DM.TBNfeNFE_TOTALCOFINS.Value        :=
    //DM.TBNfeNFE_TOTALCOFINSST.Value      :=
    //DM.TBNfeNFE_TOTALCOMISSAO.Value      :=
    //DM.TBNfeNFE_TOTALFCP.Value           :=
    //DM.TBNfeNFE_TOTALFCPST.Value         :=
    //DM.TBNfeNFE_TOTALICMS.Value          :=
    //DM.TBNfeNFE_TOTALICMSCREDSN.Value    :=
    //DM.TBNfeNFE_TOTALICMSST.Value        :=
    //DM.TBNfeNFE_TOTALICMSUFDEST.Value    :=
    //DM.TBNfeNFE_TOTALICMSUFREMET.Value   :=
    //DM.TBNfeNFE_TOTALII.Value            :=
    //DM.TBNfeNFE_TOTALIOF.Value           :=
    //DM.TBNfeNFE_TOTALIPI.Value           :=
    //DM.TBNfeNFE_TOTALISS.Value           :=
    //DM.TBNfeNFE_TOTALISSDEDUCAO.Value    :=
    //DM.TBNfeNFE_TOTALISSDESCCOND.Value   :=
    //DM.TBNfeNFE_TOTALISSDESCINCOND.Value :=
    //DM.TBNfeNFE_TOTALISSOUTROS.Value     :=
    //DM.TBNfeNFE_TOTALISSRETENCAO.Value   :=
    //DM.TBNfeNFE_TOTALITENS.Value         :=
    //DM.TBNfeNFE_TOTALPIS.Value           :=
    //DM.TBNfeNFE_TOTALPISST.Value         :=
    //DM.TBNfeNFE_TOTALPRODUTOS.Value      :=
    //DM.TBNfeNFE_TOTALSERVICOS.Value      :=
    //DM.TBNfeNFE_TOTALTRIBUTOS.Value      :=
    //DM.TBNfeNFE_TOTALTRIBUTOSEST.Value   :=
    //DM.TBNfeNFE_TOTALTRIBUTOSFED.Value   :=
    //DM.TBNfeNFE_TOTALTRIBUTOSIMP.Value   :=
    //DM.TBNfeNFE_TOTALTRIBUTOSMUN.Value   :=
    DM.TBNfeNFE_TRANSPCIDADE.Value       :=San(Req.ContentFields.Field('NFE_TRANSPCIDADE').AsString);
    DM.TBNfeNFE_TRANSPCNPJ.Value         :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_TRANSPCNPJ').AsString);
    DM.TBNfeNFE_TRANSPCPF.Value          :=FormatarCPFCNPJ(Req.ContentFields.Field('NFE_TRANSPCPF').AsString);
    DM.TBNfeNFE_TRANSPEMAIL.Value        :=San(Req.ContentFields.Field('NFE_TRANSPEMAIL').AsString);
    DM.TBNfeNFE_TRANSPENDERECO.Value     :=San(Req.ContentFields.Field('NFE_TRANSPENDERECO').AsString);
    DM.TBNfeNFE_TRANSPESTADO.Value       :=San(Req.ContentFields.Field('NFE_TRANSPESTADO').AsString);
    DM.TBNfeNFE_TRANSPFONE.Value         :=FormatarFone(Req.ContentFields.Field('NFE_TRANSPFONE').AsString);
    DM.TBNfeNFE_TRANSPIE.Value           :=San(Req.ContentFields.Field('NFE_TRANSPIE').AsString);
    DM.TBNfeNFE_TRANSPNOME.Value         :=San(Req.ContentFields.Field('NFE_TRANSPNOME').AsString);
    DM.TBNfeNFE_TRANSPORTADORA.Value     :=Req.ContentFields.Field('NFE_TRANSPORTADORA').AsInteger;
    DM.TBNfeNFE_USUARIO.Value            :=Usuario.GetValue<String>('USU_APELIDO');
    //DM.TBNfeNFE_VALORDESPACES.Value      :=
    //DM.TBNfeNFE_VALORFRETE.Value         :=
    //DM.TBNfeNFE_VALORSEGURO.Value        :=
    //DM.TBNfeNFE_VALORTOTAL.Value         :=
    DM.TBNfeNFE_VEICULOPLACA.Value       :=San(Req.ContentFields.Field('NFE_VEICULOPLACA').AsString);
    DM.TBNfeNFE_VEICULOPLACAUF.Value     :=San(Req.ContentFields.Field('NFE_VEICULOPLACAUF').AsString);
    DM.TBNfeNFE_VEICULORNTC.Value        :=San(Req.ContentFields.Field('NFE_VEICULORNTC').AsString);
    DM.TBNfeNFE_VENDEDOR.Value           :=Req.ContentFields.Field('NFE_VENDEDOR').AsInteger;
    //DM.TBNfeNFE_VIAINTERNET.Value        :=
    //DM.TBNfeNFE_VIAINTERNETSTATUS.Value  :=
    DM.TBNfeNFE_VOLUMES.Value            :=Req.ContentFields.Field('NFE_VOLUMES').AsInteger;
    DM.TBNfeNFE_VOLUMESNUM.Value         :=San(Req.ContentFields.Field('NFE_VOLUMESNUM').AsString);
    //campos novos da capa e destinatario/transportadora do cadastro.
    LerCamposEmissao(DM,Req,True);
    CopiarCliente(DM,True);
    CopiarTransportadora(DM);
    //comissao do vendedor e do representante.
    DM.TBNfeNFE_COMISSAO.AsExtended      :=GetComissaoVendedor(DM,NFE_VENDEDOR);
    //representante digitado no Angus ou, sem ele, o vendedor.
    DM.TBNfeNFE_REPRESENTANTE.Value      :=SoNumeros(Req.ContentFields.Field('NFE_REPRESENTANTE').AsString);
    if DM.TBNfeNFE_REPRESENTANTE.Value=0 then
    DM.TBNfeNFE_REPRESENTANTE.Value      :=NFE_VENDEDOR;
    DM.TBNfeNFE_COMISSAOREP.AsExtended   :=GetComissaoVendedor(DM,DM.TBNfeNFE_REPRESENTANTE.Value);
    DM.TBNfe.Post;
    //chave de acesso com o numero que o Post gerou (GEN_NFE), como o TBNfeAfterPost do Firenet.
    GerarChaveNovaNfe(DM);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBNfe.ToJSONObject);

    DM.TBNfe.Close;

    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(inserir) '+ex.Message);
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
  NFE_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    if NFE_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+NFE_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    ConferirNfeAberta(DM);

    DM.TBNfe.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(excluir) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
begin
  try
    FormMain.Logar(PrefixLog+'(parametros)');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select PAR_CONDICAOPADRAO, PAR_CFOPPADRAO, PAR_CREDITOICMSSN, PAR_COMISSAOPOR, PAR_ESPECIEPADRAO, PAR_FRETEPORCONTA, PAR_MARCAPADRAO, PAR_TABELAPRECO, '+
      'PAR_NFETIPOATENDIMENTO, PAR_NFETIPOCONSUMIDOR, PAR_NFETIPOEMISSAO, PAR_TIPOAMBIENTE, PAR_ALMOXARIFADOPADRAO, ALM_DESCRICAO, NAT_DESCRICAO, NAT_DESTACARIMPOSTOS, NAT_ENTRADASAIDA, NAT_OBSERVACOES, NAT_MOVIMENTAESTOQUE, NAT_MOVIMENTAFINANCEIRO '+
      'from PARAMETROS '+
      'left join NATUREZAS on PAR_CFOPPADRAO=NAT_CODIGO '+
      'left join ALMOXARIFADOS on PAR_ALMOXARIFADOPADRAO=ALM_CODIGO '+
      'where PAR_CODIGO=1'
    );
    DM.Query1.Open;

    Registro:=DM.Query1.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    DM.Query1.Close;

    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(parametros) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

//###### ITENS #######
function VisualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  Itens: TJSONArray;
  NFE_CODIGO, NFI_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    NFI_CODIGO:=SoNumeros(Req.ContentFields.Field('NFI_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizarItem) Venda: '+NFE_CODIGO.ToString+' Item: '+NFI_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBNfeItens.Open;
    DM.TBNfeItens.Locate('NFI_CODIGO',NFI_CODIGO,[]);

    Registro:=DM.TBNfeItens.ToJSONObject;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    DM.TBNfe.Close;
    DM.TBNfeItens.Close;

    Result:=Retorno;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(visualizarItem) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function AtualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  NFE_CODIGO, NFI_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    NFI_CODIGO:=SoNumeros(Req.ContentFields.Field('NFI_CODIGO').AsString);

    Obrigatorio(NFI_CODIGO.ToString,'Código Item','0');
    Obrigatorio(NFE_CODIGO.ToString,'Venda','0');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizarItem) Venda: '+NFE_CODIGO.ToString+' Item: '+NFI_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Venda não encontrada.');

    ConferirNfeAberta(DM);

    DM.TBNfeItens.Open;
    if not DM.TBNfeItens.Locate('NFI_CODIGO',NFI_CODIGO,[]) then
    raise Exception.Create('Erro ao localizar o registro do item para alteração. '+NFI_CODIGO.ToString);

    DM.TBNfeItens.Edit;
    DM.TBNfeItensNFI_ALIQCOFINS.Value         :=Req.ContentFields.Field('NFI_ALIQCOFINS').AsExtended;
    DM.TBNfeItensNFI_ALIQCOFINSST.Value       :=Req.ContentFields.Field('NFI_ALIQCOFINSST').AsExtended;
    DM.TBNfeItensNFI_ALIQFCP.Value            :=Req.ContentFields.Field('NFI_ALIQFCP').AsExtended;
    DM.TBNfeItensNFI_ALIQFCPST.Value          :=Req.ContentFields.Field('NFI_ALIQFCPST').AsExtended;
    DM.TBNfeItensNFI_ALIQICMS.Value           :=Req.ContentFields.Field('NFI_ALIQICMS').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSADICST.Value     :=Req.ContentFields.Field('NFI_ALIQICMSADICST').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSINTER.Value      :=Req.ContentFields.Field('NFI_ALIQICMSINTER').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSINTERPART.Value  :=Req.ContentFields.Field('NFI_ALIQICMSINTERPART').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSRED.Value        :=Req.ContentFields.Field('NFI_ALIQICMSRED').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSST.Value         :=Req.ContentFields.Field('NFI_ALIQICMSST').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSSTRET.Value      :=Req.ContentFields.Field('NFI_ALIQICMSSTRET').AsExtended;
    DM.TBNfeItensNFI_ALIQII.Value             :=Req.ContentFields.Field('NFI_ALIQII').AsExtended;
    DM.TBNfeItensNFI_ALIQIPI.Value            :=Req.ContentFields.Field('NFI_ALIQIPI').AsExtended;
    DM.TBNfeItensNFI_ALIQISS.Value            :=Req.ContentFields.Field('NFI_ALIQISS').AsExtended;
    DM.TBNfeItensNFI_ALIQPIS.Value            :=Req.ContentFields.Field('NFI_ALIQPIS').AsExtended;
    DM.TBNfeItensNFI_ALIQPISST.Value          :=Req.ContentFields.Field('NFI_ALIQPISST').AsExtended;
    DM.TBNfeItensNFI_ALMOXARIFADO.Value       :=Req.ContentFields.Field('NFI_ALMOXARIFADO').AsInteger;
    DM.TBNfeItensNFI_BASECOFINS.Value         :=Req.ContentFields.Field('NFI_BASECOFINS').AsExtended;
    DM.TBNfeItensNFI_BASECOFINSST.Value       :=Req.ContentFields.Field('NFI_BASECOFINSST').AsExtended;
    DM.TBNfeItensNFI_BASEICMS.Value           :=Req.ContentFields.Field('NFI_BASEICMS').AsExtended;
    DM.TBNfeItensNFI_BASEICMSRED.Value        :=Req.ContentFields.Field('NFI_BASEICMSRED').AsExtended;;
    DM.TBNfeItensNFI_BASEICMSST.Value         :=Req.ContentFields.Field('NFI_BASEICMSST').AsExtended;
    DM.TBNfeItensNFI_BASEICMSSTRET.Value      :=Req.ContentFields.Field('NFI_BASEICMSSTRET').AsExtended;
    DM.TBNfeItensNFI_BASEII.Value             :=Req.ContentFields.Field('NFI_BASEII').AsExtended;
    DM.TBNfeItensNFI_BASEIPI.Value            :=Req.ContentFields.Field('NFI_BASEIPI').AsExtended;
    DM.TBNfeItensNFI_BASEISS.Value            :=Req.ContentFields.Field('NFI_BASEISS').AsExtended;
    DM.TBNfeItensNFI_BASEPIS.Value            :=Req.ContentFields.Field('NFI_BASEPIS').AsExtended;
    DM.TBNfeItensNFI_BASEPISST.Value          :=Req.ContentFields.Field('NFI_BASEPISST').AsExtended;
    DM.TBNfeItensNFI_BENEFICIO.Value          :=San(Req.ContentFields.Field('NFI_BENEFICIO').AsString);
    DM.TBNfeItensNFI_CEST.Value               :=San(Req.ContentFields.Field('NFI_CEST').AsString);
    DM.TBNfeItensNFI_CFOP.Value               :=Req.ContentFields.Field('NFI_CFOP').AsInteger;
    DM.TBNfeItensNFI_CIDADEISS.Value          :=Req.ContentFields.Field('NFI_CIDADEISS').AsInteger;
    DM.TBNfeItensNFI_CLASSFISCAL.Value        :=San(Req.ContentFields.Field('NFI_CLASSFISCAL').AsString);
    //DM.TBNfeItensNFI_CODIGO.Value             :=Req.ContentFields.Field('NFI_CODIGO').AsInteger';
    DM.TBNfeItensNFI_CODIGOBARRAS.Value       :=San(Req.ContentFields.Field('NFI_CODIGOBARRAS').AsString);
    DM.TBNfeItensNFI_CODIGOFAB.Value          :=San(Req.ContentFields.Field('NFI_CODIGOFAB').AsString);
    //DM.TBNfeItensNFI_COMISSAO.Value           :=Req.ContentFields.Field('NFI_COMISSAO').AsExtended; //vem do SetarComissaoItem.
    DM.TBNfeItensNFI_COMPLEMENTO.Value        :=San(Req.ContentFields.Field('NFI_COMPLEMENTO').AsString);
    DM.TBNfeItensNFI_COMPOEBASEICMS.Value     :=San(Req.ContentFields.Field('NFI_COMPOEBASEICMS').AsString);
    DM.TBNfeItensNFI_COMPOEBASEICMSST.Value   :=San(Req.ContentFields.Field('NFI_COMPOEBASEICMSST').AsString);
    DM.TBNfeItensNFI_COMPOETOTAL.Value        :=San(Req.ContentFields.Field('NFI_COMPOETOTAL').AsString);
    DM.TBNfeItensNFI_CONVERSAO.Value          :=Req.ContentFields.Field('NFI_CONVERSAO').AsExtended;
    DM.TBNfeItensNFI_CSTCOFINS.Value          :=Req.ContentFields.Field('NFI_CSTCOFINS').AsInteger;
    DM.TBNfeItensNFI_CSTICMS.Value            :=Req.ContentFields.Field('NFI_CSTICMS').AsInteger;
    DM.TBNfeItensNFI_CSTIPI.Value             :=Req.ContentFields.Field('NFI_CSTIPI').AsInteger;
    DM.TBNfeItensNFI_CSTPIS.Value             :=Req.ContentFields.Field('NFI_CSTPIS').AsInteger;
    DM.TBNfeItensNFI_DESCMAX.Value            :=Req.ContentFields.Field('NFI_DESCMAX').AsExtended;
    DM.TBNfeItensNFI_DESCPORC.Value           :=Req.ContentFields.Field('NFI_DESCPORC').AsExtended;
    DM.TBNfeItensNFI_DESCRICAO.Value          :=San(Req.ContentFields.Field('NFI_DESCRICAO').AsString);
    DM.TBNfeItensNFI_DESCVALOR.Value          :=Req.ContentFields.Field('NFI_DESCVALOR').AsExtended;
    DM.TBNfeItensNFI_DESONERACAO.Value        :=San(Req.ContentFields.Field('NFI_DESONERACAO').AsString);
    DM.TBNfeItensNFI_DICNPJ.Value             :=FormatarCPFCNPJ(Req.ContentFields.Field('NFI_DICNPJ').AsString);
    DM.TBNfeItensNFI_DIDATA.Value             :=Req.ContentFields.Field('NFI_DIDATA').AsDate;
    DM.TBNfeItensNFI_DIDESEMBARACODATA.Value  :=Req.ContentFields.Field('NFI_DIDESEMBARACODATA').AsDate;
    DM.TBNfeItensNFI_DIDESEMBARACOLOCAL.Value :=San(Req.ContentFields.Field('NFI_DIDESEMBARACOLOCAL').AsString);
    DM.TBNfeItensNFI_DIDESEMBARACOUF.Value    :=San(Req.ContentFields.Field('NFI_DIDESEMBARACOUF').AsString);
    DM.TBNfeItensNFI_DIEXPORTADORCOD.Value    :=San(Req.ContentFields.Field('NFI_DIEXPORTADORCOD').AsString);
    DM.TBNfeItensNFI_DIINTERMEDIO.Value       :=San(Req.ContentFields.Field('NFI_DIINTERMEDIO').AsString);
    DM.TBNfeItensNFI_DINUMERO.Value           :=San(Req.ContentFields.Field('NFI_DINUMERO').AsString);
    DM.TBNfeItensNFI_DITERCEIROUF.Value       :=San(Req.ContentFields.Field('NFI_DITERCEIROUF').AsString);
    DM.TBNfeItensNFI_DITRANSPORTE.Value       :=San(Req.ContentFields.Field('NFI_DITRANSPORTE').AsString);
    DM.TBNfeItensNFI_DIVALORAFRMM.Value       :=Req.ContentFields.Field('NFI_DIVALORAFRMM').AsExtended;
    DM.TBNfeItensNFI_ENQUADRAMENTOIPI.Value   :=Req.ContentFields.Field('NFI_ENQUADRAMENTOIPI').AsInteger;
    DM.TBNfeItensNFI_EXCECAO.Value            :=Req.ContentFields.Field('NFI_EXCECAO').AsInteger;
    DM.TBNfeItensNFI_EXCHAVEACESSO.Value      :=San(Req.ContentFields.Field('NFI_EXCHAVEACESSO').AsString);
    DM.TBNfeItensNFI_EXDRAWBACK.Value         :=San(Req.ContentFields.Field('NFI_EXDRAWBACK').AsString);
    DM.TBNfeItensNFI_EXQUANTIDADE.Value       :=Req.ContentFields.Field('NFI_EXQUANTIDADE').AsExtended;
    DM.TBNfeItensNFI_EXREGISTRO.Value         :=San(Req.ContentFields.Field('NFI_EXREGISTRO').AsString);
    DM.TBNfeItensNFI_FCI.Value                :=San(Req.ContentFields.Field('NFI_FCI').AsString);
    DM.TBNfeItensNFI_INCENTIVOISS.Value       :=San(Req.ContentFields.Field('NFI_INCENTIVOISS').AsString);
    DM.TBNfeItensNFI_INDICADORISS.Value       :=San(Req.ContentFields.Field('NFI_INDICADORISS').AsString);
    DM.TBNfeItensNFI_INFOADICIONAL.Value      :=San(Req.ContentFields.Field('NFI_INFOADICIONAL').AsString,0);
    DM.TBNfeItensNFI_LOCALIZACAO.Value        :=San(Req.ContentFields.Field('NFI_LOCALIZACAO').AsString);
    DM.TBNfeItensNFI_LOTE.Value               :=San(Req.ContentFields.Field('NFI_LOTE').AsString);
    DM.TBNfeItensNFI_LUCROPORC.Value          :=Req.ContentFields.Field('NFI_LUCROPORC').AsExtended;
    DM.TBNfeItensNFI_LUCROVALOR.Value         :=Req.ContentFields.Field('NFI_LUCROVALOR').AsExtended;
    DM.TBNfeItensNFI_MODICMS.Value            :=Trim(Req.ContentFields.Field('NFI_MODICMS').AsString);
    DM.TBNfeItensNFI_MODICMSST.Value          :=Trim(Req.ContentFields.Field('NFI_MODICMSST').AsString);
    //NFI_NOTA: a nota do item nao muda (o Angus nao manda; antes ficava 0).
    DM.TBNfeItensNFI_ORIGEM.Value             :=San(Req.ContentFields.Field('NFI_ORIGEM').AsString);
    DM.TBNfeItensNFI_PAISISS.Value            :=Req.ContentFields.Field('NFI_PAISISS').AsInteger;
    DM.TBNfeItensNFI_PEDIDOCLIENTE.Value      :=San(Req.ContentFields.Field('NFI_PEDIDOCLIENTE').AsString);
    DM.TBNfeItensNFI_PEDIDOCLIENTEITEM.Value  :=Req.ContentFields.Field('NFI_PEDIDOCLIENTEITEM').AsInteger;
    DM.TBNfeItensNFI_PESO.Value               :=Req.ContentFields.Field('NFI_PESO').AsExtended;
    DM.TBNfeItensNFI_PESOTOTAL.Value          :=Req.ContentFields.Field('NFI_PESOTOTAL').AsExtended;
    DM.TBNfeItensNFI_PRECOCUSTO.Value         :=Req.ContentFields.Field('NFI_PRECOCUSTO').AsExtended;
    DM.TBNfeItensNFI_PRECOCUSTOTOTAL.Value    :=Req.ContentFields.Field('NFI_PRECOCUSTOTOTAL').AsExtended;
    DM.TBNfeItensNFI_PROCESSOISS.Value        :=San(Req.ContentFields.Field('NFI_PROCESSOISS').AsString);
    DM.TBNfeItensNFI_PRODUTO.Value            :=Req.ContentFields.Field('NFI_PRODUTO').AsInteger;
    DM.TBNfeItensNFI_PRODUTOREAL.Value        :=Req.ContentFields.Field('NFI_PRODUTOREAL').AsInteger;
    DM.TBNfeItensNFI_QUANTIDADE.Value         :=Req.ContentFields.Field('NFI_QUANTIDADE').AsExtended;
    DM.TBNfeItensNFI_QUANTIDADETROCA.Value    :=Req.ContentFields.Field('NFI_QUANTIDADETROCA').AsExtended;
    //NFI_SEQUENCIA: mantem a do item (o Angus nao manda; antes ficava 0).
    DM.TBNfeItensNFI_SERVICOISS.Value         :=San(Req.ContentFields.Field('NFI_SERVICOISS').AsString);
    DM.TBNfeItensNFI_SOMACOFINSST.Value       :=San(Req.ContentFields.Field('NFI_SOMACOFINSST').AsString);
    DM.TBNfeItensNFI_SOMAPISST.Value          :=San(Req.ContentFields.Field('NFI_SOMAPISST').AsString);
    DM.TBNfeItensNFI_TIPO.Value               :=San(Req.ContentFields.Field('NFI_TIPO').AsString);
    DM.TBNfeItensNFI_TIPOISS.Value            :=San(Req.ContentFields.Field('NFI_TIPOISS').AsString);
    DM.TBNfeItensNFI_UNIDADE.Value            :=San(Req.ContentFields.Field('NFI_UNIDADE').AsString);
    DM.TBNfeItensNFI_VALORACESSORIAS.Value    :=Req.ContentFields.Field('NFI_VALORACESSORIAS').AsExtended;
    DM.TBNfeItensNFI_VALORADUANA.Value        :=Req.ContentFields.Field('NFI_VALORADUANA').AsExtended;
    DM.TBNfeItensNFI_VALORCOFINS.Value        :=Req.ContentFields.Field('NFI_VALORCOFINS').AsExtended;
    DM.TBNfeItensNFI_VALORCOFINSST.Value      :=Req.ContentFields.Field('NFI_VALORCOFINSST').AsExtended;
    DM.TBNfeItensNFI_VALORCOMISSAO.Value      :=Req.ContentFields.Field('NFI_VALORCOMISSAO').AsExtended;
    DM.TBNfeItensNFI_VALORFCP.Value           :=Req.ContentFields.Field('NFI_VALORFCP').AsExtended;
    DM.TBNfeItensNFI_VALORFCPST.Value         :=Req.ContentFields.Field('NFI_VALORFCPST').AsExtended;
    DM.TBNfeItensNFI_VALORFRETE.Value         :=Req.ContentFields.Field('NFI_VALORFRETE').AsExtended;
    DM.TBNfeItensNFI_VALORICMS.Value          :=Req.ContentFields.Field('NFI_VALORICMS').AsExtended;
    DM.TBNfeItensNFI_VALORICMSCREDSN.Value    :=Req.ContentFields.Field('NFI_VALORICMSCREDSN').AsExtended;
    DM.TBNfeItensNFI_VALORICMSDESONERADO.Value:=Req.ContentFields.Field('NFI_VALORICMSDESONERADO').AsExtended;
    DM.TBNfeItensNFI_VALORICMSST.Value        :=Req.ContentFields.Field('NFI_VALORICMSST').AsExtended;
    DM.TBNfeItensNFI_VALORICMSSTRET.Value     :=Req.ContentFields.Field('NFI_VALORICMSSTRET').AsExtended;
    DM.TBNfeItensNFI_VALORICMSSUBSTITUTO.Value:=Req.ContentFields.Field('NFI_VALORICMSSUBSTITUTO').AsExtended;
    DM.TBNfeItensNFI_VALORICMSUFDEST.Value    :=Req.ContentFields.Field('NFI_VALORICMSUFDEST').AsExtended;
    DM.TBNfeItensNFI_VALORICMSUFREMET.Value   :=Req.ContentFields.Field('NFI_VALORICMSUFREMET').AsExtended;
    DM.TBNfeItensNFI_VALORII.Value            :=Req.ContentFields.Field('NFI_VALORII').AsExtended;
    DM.TBNfeItensNFI_VALORIOF.Value           :=Req.ContentFields.Field('NFI_VALORIOF').AsExtended;
    DM.TBNfeItensNFI_VALORIPI.Value           :=Req.ContentFields.Field('NFI_VALORIPI').AsExtended;
    DM.TBNfeItensNFI_VALORISS.Value           :=Req.ContentFields.Field('NFI_VALORISS').AsExtended;
    DM.TBNfeItensNFI_VALORISSDEDUCAO.Value    :=Req.ContentFields.Field('NFI_VALORISSDEDUCAO').AsExtended;
    DM.TBNfeItensNFI_VALORISSDESCCOND.Value   :=Req.ContentFields.Field('NFI_VALORISSDESCCOND').AsExtended;
    DM.TBNfeItensNFI_VALORISSDESCINCOND.Value :=Req.ContentFields.Field('NFI_VALORISSDESCINCOND').AsExtended;
    DM.TBNfeItensNFI_VALORISSOUTROS.Value     :=Req.ContentFields.Field('NFI_VALORISSOUTROS').AsExtended;
    DM.TBNfeItensNFI_VALORISSRETENCAO.Value   :=Req.ContentFields.Field('NFI_VALORISSRETENCAO').AsExtended;
    DM.TBNfeItensNFI_VALORPIS.Value           :=Req.ContentFields.Field('NFI_VALORPIS').AsExtended;
    DM.TBNfeItensNFI_VALORPISST.Value         :=Req.ContentFields.Field('NFI_VALORPISST').AsExtended;
    DM.TBNfeItensNFI_VALORSEGURO.Value        :=Req.ContentFields.Field('NFI_VALORSEGURO').AsExtended;
    DM.TBNfeItensNFI_VALORTOTAL.Value         :=Req.ContentFields.Field('NFI_VALORTOTAL').AsExtended;
    DM.TBNfeItensNFI_VALORTOTALBRUTO.Value    :=Req.ContentFields.Field('NFI_VALORTOTALBRUTO').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOS.Value      :=Req.ContentFields.Field('NFI_VALORTRIBUTOS').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSEST.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSEST').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSFED.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSFED').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSIMP.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSIMP').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSMUN.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSMUN').AsExtended;
    DM.TBNfeItensNFI_VALORUNIT.Value          :=Req.ContentFields.Field('NFI_VALORUNIT').AsExtended;
    GravarReformaItem(DM,Req);
    SetarComissaoItem(DM);
    DM.TBNfeItens.Post;
    DM.TBNfeItens.Close;

    DM.CalcularTotaisNFe(True);

    DM.TBNfe.Close;

    Result:=Visualizar(DM,Req); //req contem NFE_CODIGO.

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(atualizarItem) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function InserirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  NFI_PRODUTO, NFE_CODIGO: Integer;
  NFI_QUANTIDADE: Extended;
begin
  Usuario:=nil;
  try
    NFI_PRODUTO   :=SoNumeros(Req.ContentFields.Field('NFI_PRODUTO').AsString);
    NFE_CODIGO    :=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    NFI_QUANTIDADE:=Req.ContentFields.Field('NFI_QUANTIDADE').AsExtended;

    Obrigatorio(NFI_PRODUTO.ToString,'Produto','0');
    Obrigatorio(NFE_CODIGO.ToString,'Venda','0');

    if NFI_QUANTIDADE<=0 then
    raise Exception.Create('A quantidade não pode ser menor ou igual a zero');

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Pedido de venda não localizado.');

    ConferirNfeAberta(DM);

    DM.TBParametros.Close;
    DM.TBParametros.ParamByName('codigo').AsInteger:=1;
    DM.TBParametros.Open;

    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=NFI_PRODUTO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then
    raise Exception.Create('Produto não localizado.');

    DM.TBProdutosQtde.Open;
    if DM.TBProdutosQtde.IsEmpty then
    raise Exception.Create('Não existe almoxarifado cadastrado para este produto.');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserirItem) Venda: '+NFE_CODIGO.ToString+' Produto: '+NFI_PRODUTO.ToString);

    DM.TBNfeItens.Open;
    DM.TBNfeItens.Insert;
    DM.TBNfeItensNFI_ALIQCOFINS.Value         :=Req.ContentFields.Field('NFI_ALIQCOFINS').AsExtended;
    DM.TBNfeItensNFI_ALIQCOFINSST.Value       :=Req.ContentFields.Field('NFI_ALIQCOFINSST').AsExtended;
    DM.TBNfeItensNFI_ALIQFCP.Value            :=Req.ContentFields.Field('NFI_ALIQFCP').AsExtended;
    DM.TBNfeItensNFI_ALIQFCPST.Value          :=Req.ContentFields.Field('NFI_ALIQFCPST').AsExtended;
    DM.TBNfeItensNFI_ALIQICMS.Value           :=Req.ContentFields.Field('NFI_ALIQICMS').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSADICST.Value     :=Req.ContentFields.Field('NFI_ALIQICMSADICST').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSINTER.Value      :=Req.ContentFields.Field('NFI_ALIQICMSINTER').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSINTERPART.Value  :=Req.ContentFields.Field('NFI_ALIQICMSINTERPART').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSRED.Value        :=Req.ContentFields.Field('NFI_ALIQICMSRED').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSST.Value         :=Req.ContentFields.Field('NFI_ALIQICMSST').AsExtended;
    DM.TBNfeItensNFI_ALIQICMSSTRET.Value      :=Req.ContentFields.Field('NFI_ALIQICMSSTRET').AsExtended;
    DM.TBNfeItensNFI_ALIQII.Value             :=Req.ContentFields.Field('NFI_ALIQII').AsExtended;
    DM.TBNfeItensNFI_ALIQIPI.Value            :=Req.ContentFields.Field('NFI_ALIQIPI').AsExtended;
    DM.TBNfeItensNFI_ALIQISS.Value            :=Req.ContentFields.Field('NFI_ALIQISS').AsExtended;
    DM.TBNfeItensNFI_ALIQPIS.Value            :=Req.ContentFields.Field('NFI_ALIQPIS').AsExtended;
    DM.TBNfeItensNFI_ALIQPISST.Value          :=Req.ContentFields.Field('NFI_ALIQPISST').AsExtended;
    DM.TBNfeItensNFI_ALMOXARIFADO.Value       :=Req.ContentFields.Field('NFI_ALMOXARIFADO').AsInteger;
    DM.TBNfeItensNFI_BASECOFINS.Value         :=Req.ContentFields.Field('NFI_BASECOFINS').AsExtended;
    DM.TBNfeItensNFI_BASECOFINSST.Value       :=Req.ContentFields.Field('NFI_BASECOFINSST').AsExtended;
    DM.TBNfeItensNFI_BASEICMS.Value           :=Req.ContentFields.Field('NFI_BASEICMS').AsExtended;
    DM.TBNfeItensNFI_BASEICMSRED.Value        :=Req.ContentFields.Field('NFI_BASEICMSRED').AsExtended;;
    DM.TBNfeItensNFI_BASEICMSST.Value         :=Req.ContentFields.Field('NFI_BASEICMSST').AsExtended;
    DM.TBNfeItensNFI_BASEICMSSTRET.Value      :=Req.ContentFields.Field('NFI_BASEICMSSTRET').AsExtended;
    DM.TBNfeItensNFI_BASEII.Value             :=Req.ContentFields.Field('NFI_BASEII').AsExtended;
    DM.TBNfeItensNFI_BASEIPI.Value            :=Req.ContentFields.Field('NFI_BASEIPI').AsExtended;
    DM.TBNfeItensNFI_BASEISS.Value            :=Req.ContentFields.Field('NFI_BASEISS').AsExtended;
    DM.TBNfeItensNFI_BASEPIS.Value            :=Req.ContentFields.Field('NFI_BASEPIS').AsExtended;
    DM.TBNfeItensNFI_BASEPISST.Value          :=Req.ContentFields.Field('NFI_BASEPISST').AsExtended;
    DM.TBNfeItensNFI_BENEFICIO.Value          :=San(Req.ContentFields.Field('NFI_BENEFICIO').AsString);
    DM.TBNfeItensNFI_CEST.Value               :=San(Req.ContentFields.Field('NFI_CEST').AsString);
    DM.TBNfeItensNFI_CFOP.Value               :=Req.ContentFields.Field('NFI_CFOP').AsInteger;
    DM.TBNfeItensNFI_CIDADEISS.Value          :=Req.ContentFields.Field('NFI_CIDADEISS').AsInteger;
    DM.TBNfeItensNFI_CLASSFISCAL.Value        :=San(Req.ContentFields.Field('NFI_CLASSFISCAL').AsString);
    //DM.TBNfeItensNFI_CODIGO.Value             :=Req.ContentFields.Field('NFI_CODIGO').AsInteger';
    DM.TBNfeItensNFI_CODIGOBARRAS.Value       :=San(Req.ContentFields.Field('NFI_CODIGOBARRAS').AsString);
    DM.TBNfeItensNFI_CODIGOFAB.Value          :=San(Req.ContentFields.Field('NFI_CODIGOFAB').AsString);
    //DM.TBNfeItensNFI_COMISSAO.Value           :=Req.ContentFields.Field('NFI_COMISSAO').AsExtended; //vem do SetarComissaoItem.
    DM.TBNfeItensNFI_COMPLEMENTO.Value        :=San(Req.ContentFields.Field('NFI_COMPLEMENTO').AsString);
    DM.TBNfeItensNFI_COMPOEBASEICMS.Value     :=San(Req.ContentFields.Field('NFI_COMPOEBASEICMS').AsString);
    DM.TBNfeItensNFI_COMPOEBASEICMSST.Value   :=San(Req.ContentFields.Field('NFI_COMPOEBASEICMSST').AsString);
    DM.TBNfeItensNFI_COMPOETOTAL.Value        :=San(Req.ContentFields.Field('NFI_COMPOETOTAL').AsString);
    DM.TBNfeItensNFI_CONVERSAO.Value          :=Req.ContentFields.Field('NFI_CONVERSAO').AsExtended;
    DM.TBNfeItensNFI_CSTCOFINS.Value          :=Req.ContentFields.Field('NFI_CSTCOFINS').AsInteger;
    DM.TBNfeItensNFI_CSTICMS.Value            :=Req.ContentFields.Field('NFI_CSTICMS').AsInteger;
    DM.TBNfeItensNFI_CSTIPI.Value             :=Req.ContentFields.Field('NFI_CSTIPI').AsInteger;
    DM.TBNfeItensNFI_CSTPIS.Value             :=Req.ContentFields.Field('NFI_CSTPIS').AsInteger;
    DM.TBNfeItensNFI_DESCMAX.Value            :=Req.ContentFields.Field('NFI_DESCMAX').AsExtended;
    DM.TBNfeItensNFI_DESCPORC.Value           :=Req.ContentFields.Field('NFI_DESCPORC').AsExtended;
    DM.TBNfeItensNFI_DESCRICAO.Value          :=San(Req.ContentFields.Field('NFI_DESCRICAO').AsString);
    DM.TBNfeItensNFI_DESCVALOR.Value          :=Req.ContentFields.Field('NFI_DESCVALOR').AsExtended;
    DM.TBNfeItensNFI_DESONERACAO.Value        :=San(Req.ContentFields.Field('NFI_DESONERACAO').AsString);
    DM.TBNfeItensNFI_DICNPJ.Value             :=FormatarCPFCNPJ(Req.ContentFields.Field('NFI_DICNPJ').AsString);
    DM.TBNfeItensNFI_DIDATA.Value             :=Req.ContentFields.Field('NFI_DIDATA').AsDate;
    DM.TBNfeItensNFI_DIDESEMBARACODATA.Value  :=Req.ContentFields.Field('NFI_DIDESEMBARACODATA').AsDate;
    DM.TBNfeItensNFI_DIDESEMBARACOLOCAL.Value :=San(Req.ContentFields.Field('NFI_DIDESEMBARACOLOCAL').AsString);
    DM.TBNfeItensNFI_DIDESEMBARACOUF.Value    :=San(Req.ContentFields.Field('NFI_DIDESEMBARACOUF').AsString);
    DM.TBNfeItensNFI_DIEXPORTADORCOD.Value    :=San(Req.ContentFields.Field('NFI_DIEXPORTADORCOD').AsString);
    DM.TBNfeItensNFI_DIINTERMEDIO.Value       :=San(Req.ContentFields.Field('NFI_DIINTERMEDIO').AsString);
    DM.TBNfeItensNFI_DINUMERO.Value           :=San(Req.ContentFields.Field('NFI_DINUMERO').AsString);
    DM.TBNfeItensNFI_DITERCEIROUF.Value       :=San(Req.ContentFields.Field('NFI_DITERCEIROUF').AsString);
    DM.TBNfeItensNFI_DITRANSPORTE.Value       :=San(Req.ContentFields.Field('NFI_DITRANSPORTE').AsString);
    DM.TBNfeItensNFI_DIVALORAFRMM.Value       :=Req.ContentFields.Field('NFI_DIVALORAFRMM').AsExtended;
    DM.TBNfeItensNFI_ENQUADRAMENTOIPI.Value   :=Req.ContentFields.Field('NFI_ENQUADRAMENTOIPI').AsInteger;
    DM.TBNfeItensNFI_EXCECAO.Value            :=Req.ContentFields.Field('NFI_EXCECAO').AsInteger;
    DM.TBNfeItensNFI_EXCHAVEACESSO.Value      :=San(Req.ContentFields.Field('NFI_EXCHAVEACESSO').AsString);
    DM.TBNfeItensNFI_EXDRAWBACK.Value         :=San(Req.ContentFields.Field('NFI_EXDRAWBACK').AsString);
    DM.TBNfeItensNFI_EXQUANTIDADE.Value       :=Req.ContentFields.Field('NFI_EXQUANTIDADE').AsExtended;
    DM.TBNfeItensNFI_EXREGISTRO.Value         :=San(Req.ContentFields.Field('NFI_EXREGISTRO').AsString);
    DM.TBNfeItensNFI_FCI.Value                :=San(Req.ContentFields.Field('NFI_FCI').AsString);
    DM.TBNfeItensNFI_INCENTIVOISS.Value       :=San(Req.ContentFields.Field('NFI_INCENTIVOISS').AsString);
    DM.TBNfeItensNFI_INDICADORISS.Value       :=San(Req.ContentFields.Field('NFI_INDICADORISS').AsString);
    DM.TBNfeItensNFI_INFOADICIONAL.Value      :=San(Req.ContentFields.Field('NFI_INFOADICIONAL').AsString,0);
    DM.TBNfeItensNFI_LOCALIZACAO.Value        :=San(Req.ContentFields.Field('NFI_LOCALIZACAO').AsString);
    DM.TBNfeItensNFI_LOTE.Value               :=San(Req.ContentFields.Field('NFI_LOTE').AsString);
    DM.TBNfeItensNFI_LUCROPORC.Value          :=Req.ContentFields.Field('NFI_LUCROPORC').AsExtended;
    DM.TBNfeItensNFI_LUCROVALOR.Value         :=Req.ContentFields.Field('NFI_LUCROVALOR').AsExtended;
    DM.TBNfeItensNFI_MODICMS.Value            :=Trim(Req.ContentFields.Field('NFI_MODICMS').AsString);
    DM.TBNfeItensNFI_MODICMSST.Value          :=Trim(Req.ContentFields.Field('NFI_MODICMSST').AsString);
    DM.TBNfeItensNFI_NOTA.Value               :=DM.TBNfeNFE_CODIGO.Value; //Req.ContentFields.Field('NFI_VENDA').AsInteger;
    DM.TBNfeItensNFI_ORIGEM.Value             :=San(Req.ContentFields.Field('NFI_ORIGEM').AsString);
    DM.TBNfeItensNFI_PAISISS.Value            :=Req.ContentFields.Field('NFI_PAISISS').AsInteger;
    DM.TBNfeItensNFI_PEDIDOCLIENTE.Value      :=San(Req.ContentFields.Field('NFI_PEDIDOCLIENTE').AsString);
    DM.TBNfeItensNFI_PEDIDOCLIENTEITEM.Value  :=Req.ContentFields.Field('NFI_PEDIDOCLIENTEITEM').AsInteger;
    DM.TBNfeItensNFI_PESO.Value               :=Req.ContentFields.Field('NFI_PESO').AsExtended;
    DM.TBNfeItensNFI_PESOTOTAL.Value          :=Req.ContentFields.Field('NFI_PESOTOTAL').AsExtended;
    DM.TBNfeItensNFI_PRECOCUSTO.Value         :=Req.ContentFields.Field('NFI_PRECOCUSTO').AsExtended;
    DM.TBNfeItensNFI_PRECOCUSTOTOTAL.Value    :=Req.ContentFields.Field('NFI_PRECOCUSTOTOTAL').AsExtended;
    DM.TBNfeItensNFI_PROCESSOISS.Value        :=San(Req.ContentFields.Field('NFI_PROCESSOISS').AsString);
    DM.TBNfeItensNFI_PRODUTO.Value            :=Req.ContentFields.Field('NFI_PRODUTO').AsInteger;
    DM.TBNfeItensNFI_PRODUTOREAL.Value        :=Req.ContentFields.Field('NFI_PRODUTOREAL').AsInteger;
    DM.TBNfeItensNFI_QUANTIDADE.Value         :=Req.ContentFields.Field('NFI_QUANTIDADE').AsExtended;
    DM.TBNfeItensNFI_QUANTIDADETROCA.Value    :=Req.ContentFields.Field('NFI_QUANTIDADETROCA').AsExtended;
    //DM.TBNfeItensNFI_SEQUENCIA.Value          := setado no after insert.
    DM.TBNfeItensNFI_SERVICOISS.Value         :=San(Req.ContentFields.Field('NFI_SERVICOISS').AsString);
    DM.TBNfeItensNFI_SOMACOFINSST.Value       :=San(Req.ContentFields.Field('NFI_SOMACOFINSST').AsString);
    DM.TBNfeItensNFI_SOMAPISST.Value          :=San(Req.ContentFields.Field('NFI_SOMAPISST').AsString);
    DM.TBNfeItensNFI_TIPO.Value               :=San(Req.ContentFields.Field('NFI_TIPO').AsString);
    DM.TBNfeItensNFI_TIPOISS.Value            :=San(Req.ContentFields.Field('NFI_TIPOISS').AsString);
    DM.TBNfeItensNFI_UNIDADE.Value            :=San(Req.ContentFields.Field('NFI_UNIDADE').AsString);
    DM.TBNfeItensNFI_VALORACESSORIAS.Value    :=Req.ContentFields.Field('NFI_VALORACESSORIAS').AsExtended;
    DM.TBNfeItensNFI_VALORADUANA.Value        :=Req.ContentFields.Field('NFI_VALORADUANA').AsExtended;
    DM.TBNfeItensNFI_VALORCOFINS.Value        :=Req.ContentFields.Field('NFI_VALORCOFINS').AsExtended;
    DM.TBNfeItensNFI_VALORCOFINSST.Value      :=Req.ContentFields.Field('NFI_VALORCOFINSST').AsExtended;
    DM.TBNfeItensNFI_VALORCOMISSAO.Value      :=Req.ContentFields.Field('NFI_VALORCOMISSAO').AsExtended;
    DM.TBNfeItensNFI_VALORFCP.Value           :=Req.ContentFields.Field('NFI_VALORFCP').AsExtended;
    DM.TBNfeItensNFI_VALORFCPST.Value         :=Req.ContentFields.Field('NFI_VALORFCPST').AsExtended;
    DM.TBNfeItensNFI_VALORFRETE.Value         :=Req.ContentFields.Field('NFI_VALORFRETE').AsExtended;
    DM.TBNfeItensNFI_VALORICMS.Value          :=Req.ContentFields.Field('NFI_VALORICMS').AsExtended;
    DM.TBNfeItensNFI_VALORICMSCREDSN.Value    :=Req.ContentFields.Field('NFI_VALORICMSCREDSN').AsExtended;
    DM.TBNfeItensNFI_VALORICMSDESONERADO.Value:=Req.ContentFields.Field('NFI_VALORICMSDESONERADO').AsExtended;
    DM.TBNfeItensNFI_VALORICMSST.Value        :=Req.ContentFields.Field('NFI_VALORICMSST').AsExtended;
    DM.TBNfeItensNFI_VALORICMSSTRET.Value     :=Req.ContentFields.Field('NFI_VALORICMSSTRET').AsExtended;
    DM.TBNfeItensNFI_VALORICMSSUBSTITUTO.Value:=Req.ContentFields.Field('NFI_VALORICMSSUBSTITUTO').AsExtended;
    DM.TBNfeItensNFI_VALORICMSUFDEST.Value    :=Req.ContentFields.Field('NFI_VALORICMSUFDEST').AsExtended;
    DM.TBNfeItensNFI_VALORICMSUFREMET.Value   :=Req.ContentFields.Field('NFI_VALORICMSUFREMET').AsExtended;
    DM.TBNfeItensNFI_VALORII.Value            :=Req.ContentFields.Field('NFI_VALORII').AsExtended;
    DM.TBNfeItensNFI_VALORIOF.Value           :=Req.ContentFields.Field('NFI_VALORIOF').AsExtended;
    DM.TBNfeItensNFI_VALORIPI.Value           :=Req.ContentFields.Field('NFI_VALORIPI').AsExtended;
    DM.TBNfeItensNFI_VALORISS.Value           :=Req.ContentFields.Field('NFI_VALORISS').AsExtended;
    DM.TBNfeItensNFI_VALORISSDEDUCAO.Value    :=Req.ContentFields.Field('NFI_VALORISSDEDUCAO').AsExtended;
    DM.TBNfeItensNFI_VALORISSDESCCOND.Value   :=Req.ContentFields.Field('NFI_VALORISSDESCCOND').AsExtended;
    DM.TBNfeItensNFI_VALORISSDESCINCOND.Value :=Req.ContentFields.Field('NFI_VALORISSDESCINCOND').AsExtended;
    DM.TBNfeItensNFI_VALORISSOUTROS.Value     :=Req.ContentFields.Field('NFI_VALORISSOUTROS').AsExtended;
    DM.TBNfeItensNFI_VALORISSRETENCAO.Value   :=Req.ContentFields.Field('NFI_VALORISSRETENCAO').AsExtended;
    DM.TBNfeItensNFI_VALORPIS.Value           :=Req.ContentFields.Field('NFI_VALORPIS').AsExtended;
    DM.TBNfeItensNFI_VALORPISST.Value         :=Req.ContentFields.Field('NFI_VALORPISST').AsExtended;
    DM.TBNfeItensNFI_VALORSEGURO.Value        :=Req.ContentFields.Field('NFI_VALORSEGURO').AsExtended;
    DM.TBNfeItensNFI_VALORTOTAL.Value         :=Req.ContentFields.Field('NFI_VALORTOTAL').AsExtended;
    DM.TBNfeItensNFI_VALORTOTALBRUTO.Value    :=Req.ContentFields.Field('NFI_VALORTOTALBRUTO').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOS.Value      :=Req.ContentFields.Field('NFI_VALORTRIBUTOS').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSEST.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSEST').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSFED.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSFED').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSIMP.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSIMP').AsExtended;
    DM.TBNfeItensNFI_VALORTRIBUTOSMUN.Value   :=Req.ContentFields.Field('NFI_VALORTRIBUTOSMUN').AsExtended;
    DM.TBNfeItensNFI_VALORUNIT.Value          :=Req.ContentFields.Field('NFI_VALORUNIT').AsExtended;
    GravarReformaItem(DM,Req);
    SetarComissaoItem(DM);
    DM.TBNfeItens.Post;
    DM.TBNfeItens.Close;

    DM.CalcularTotaisNFe(True);

    DM.TBNfe.Close;
    DM.TBParametros.Close;
    DM.TBProdutos.Close;

    Result:=Visualizar(DM,Req); //req contem NFE_CODIGO.

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(inserirItem) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function ExcluirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  NFE_CODIGO, NFI_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    NFI_CODIGO:=SoNumeros(Req.ContentFields.Field('NFI_CODIGO').AsString);
    if NFE_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluirItem) '+NFI_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    ConferirNfeAberta(DM);

    DM.TBNfeItens.Open;
    if not DM.TBNfeItens.Locate('NFI_CODIGO',NFI_CODIGO,[]) then
    raise Exception.Create('Erro ao localizar o registro.');

    DM.TBNfeItens.Delete;
    DM.TRNfeItens.Commit;

    DM.CalcularTotaisNFe(True);
    ReordenarItens(DM,NFE_CODIGO);

    //AtualizarTotaisConsulta(DM,COS_CODIGO);
    Result:=Visualizar(DM,Req); //req contem COS_CODIGO.

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(excluirItem) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

procedure SetarComissaoItem(DM: TDMFirenet);
// Percentual de comissao do item, como no Firenet: com NFE_COMISSAOPOR='V' (PAR_COMISSAOPOR) vem da capa (vendedor e representante), senao do cadastro do produto.
begin
  if DM.TBNfeNFE_COMISSAOPOR.Value='V' then
  begin
    DM.TBNfeItensNFI_COMISSAO.Value   :=DM.TBNfeNFE_COMISSAO.Value;
    DM.TBNfeItensNFI_COMISSAOREP.Value:=DM.TBNfeNFE_COMISSAOREP.Value;
  end else
  begin
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select PRO_COMISSAO from PRODUTOS where PRO_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=DM.TBNfeItensNFI_PRODUTO.Value;
    DM.Query1.Open;
    DM.TBNfeItensNFI_COMISSAO.AsExtended   :=DM.Query1.FieldByName('PRO_COMISSAO').AsExtended;
    DM.TBNfeItensNFI_COMISSAOREP.AsExtended:=DM.Query1.FieldByName('PRO_COMISSAO').AsExtended;
    DM.Query1.Close;
  end;
end;

function RegraFiscalItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//campos da reforma tributaria do item pela regra fiscal. Dois modos, como no FormNfeItens do Firenet:
//- PRO_CODIGO (produto escolhido): regra do produto (PRO_REGRAFISCAL), com o IBS UF da propria regra (RGF_ALIQIBSUF); na venda ele vem
//  da tabela de aliquotas pela UF.
//- RGF_CODIGO (botao "Aplicar outra regra fiscal", PngBitBtn1Click): so CBS, reducoes e classificacoes.
//So leitura: o front aplica no item.
var
  Retorno, Valores: TJSONObject;
  PRO_CODIGO, RGF_CODIGO: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(regrafiscal) Produto: '+PRO_CODIGO.ToString+' Regra: '+RGF_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    if RGF_CODIGO<>0 then
    begin
      DM.Query1.SQL.Add(
        'select RGF_ALIQCBS, RGF_CLASSTRIBIBSCBS, RGF_CLASSTRIBIS, '+
        'IBSCBS.CLT_ALIQCBSRED as CLT_ALIQCBSRED_IC, IBSCBS.CLT_ALIQIBSRED as CLT_ALIQIBSRED_IC '+
        'from REGRASFISCAIS '+
        'left join CLASSTRIB IBSCBS on RGF_CLASSTRIBIBSCBS=IBSCBS.CLT_CODIGO '+
        'where RGF_CODIGO=:regra');
      DM.Query1.ParamByName('regra').AsInteger:=RGF_CODIGO;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then
      raise Exception.Create('Regra fiscal não localizada.');

      Valores:=TJSONObject.Create;
      Valores.AddPair('NFI_ALIQCBS',         TJSONNumber.Create(DM.Query1.FieldByName('RGF_ALIQCBS').AsExtended));
      Valores.AddPair('NFI_ALIQCBSRED',      TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQCBSRED_IC').AsExtended));
      Valores.AddPair('NFI_ALIQIBSMUNRED',   TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQIBSRED_IC').AsExtended));
      Valores.AddPair('NFI_ALIQIBSUFRED',    TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQIBSRED_IC').AsExtended));
      Valores.AddPair('NFI_CLASSTRIBIBSCBS', DM.Query1.FieldByName('RGF_CLASSTRIBIBSCBS').AsString);
      Valores.AddPair('NFI_CLASSTRIBIS',     DM.Query1.FieldByName('RGF_CLASSTRIBIS').AsString);
    end else
    begin
      //regra fiscal do produto, com as reducoes da classificacao tributaria (mesmo join da TBRegrasFiscais do Firenet).
      //sem regra, os campos voltam zerados, como no Firenet.
      DM.Query1.SQL.Add(
        'select RGF_ALIQCBS, RGF_ALIQIBSMUN, RGF_ALIQIBSUF, RGF_ALIQIS, RGF_CLASSTRIBIBSCBS, RGF_CLASSTRIBIS, RGF_CREDITOPRES, '+
        'IBSCBS.CLT_ALIQCBSRED as CLT_ALIQCBSRED_IC, IBSCBS.CLT_ALIQIBSRED as CLT_ALIQIBSRED_IC '+
        'from PRODUTOS '+
        'left join REGRASFISCAIS on PRO_REGRAFISCAL=RGF_CODIGO '+
        'left join CLASSTRIB IBSCBS on RGF_CLASSTRIBIBSCBS=IBSCBS.CLT_CODIGO '+
        'where PRO_CODIGO=:produto');
      DM.Query1.ParamByName('produto').AsInteger:=PRO_CODIGO;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then
      raise Exception.Create('Produto não localizado.');

      Valores:=TJSONObject.Create;
      Valores.AddPair('NFI_ALIQCBS',         TJSONNumber.Create(DM.Query1.FieldByName('RGF_ALIQCBS').AsExtended));
      Valores.AddPair('NFI_ALIQCBSRED',      TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQCBSRED_IC').AsExtended));
      Valores.AddPair('NFI_ALIQIBSMUN',      TJSONNumber.Create(DM.Query1.FieldByName('RGF_ALIQIBSMUN').AsExtended));
      Valores.AddPair('NFI_ALIQIBSMUNRED',   TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQIBSRED_IC').AsExtended));
      Valores.AddPair('NFI_ALIQIBSUF',       TJSONNumber.Create(DM.Query1.FieldByName('RGF_ALIQIBSUF').AsExtended));
      Valores.AddPair('NFI_ALIQIBSUFRED',    TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQIBSRED_IC').AsExtended));
      Valores.AddPair('NFI_ALIQIS',          TJSONNumber.Create(DM.Query1.FieldByName('RGF_ALIQIS').AsExtended));
      Valores.AddPair('NFI_CLASSTRIBIBSCBS', DM.Query1.FieldByName('RGF_CLASSTRIBIBSCBS').AsString);
      Valores.AddPair('NFI_CLASSTRIBIS',     DM.Query1.FieldByName('RGF_CLASSTRIBIS').AsString);
      Valores.AddPair('NFI_CBSCREDITOPRES',  DM.Query1.FieldByName('RGF_CREDITOPRES').AsString);
      Valores.AddPair('NFI_IBSCREDITOPRES',  DM.Query1.FieldByName('RGF_CREDITOPRES').AsString);
    end;
    DM.Query1.Close;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Valores);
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

//###### AUXILIARES #######

procedure LerCamposEmissao(DM: TDMFirenet; Req: THorseRequest; Inserindo: Boolean);
//campos da capa que o Angus passou a mandar: data de emissao, finalidade, tipo de emissao, intermediador, modelo, serie e IRRF.
//Na inclusao, vazio mantem o padrao do AfterInsert.

  function Valor(const Nome: String): String;
  begin
    Result:=Trim(Req.ContentFields.Field(Nome).AsString);
  end;

begin
  if Valor('NFE_DTEMISSAO')<>''   then DM.TBNfeNFE_DTEMISSAO.Value:=Req.ContentFields.Field('NFE_DTEMISSAO').AsDate;
  if Valor('NFE_FINALIDADE')<>''  then DM.TBNfeNFE_FINALIDADE.Value:=Valor('NFE_FINALIDADE');
  if Valor('NFE_TIPOEMISSAO')<>'' then DM.TBNfeNFE_TIPOEMISSAO.Value:=Valor('NFE_TIPOEMISSAO');
  if Valor('NFE_INTERMEDIADOR')<>'' then DM.TBNfeNFE_INTERMEDIADOR.Value:=Valor('NFE_INTERMEDIADOR');
  if (not Inserindo) or (Valor('NFE_INTERMEDIADORCNPJ')<>'') then
  begin
    if Valor('NFE_INTERMEDIADORCNPJ')='' then
    DM.TBNfeNFE_INTERMEDIADORCNPJ.Clear else
    DM.TBNfeNFE_INTERMEDIADORCNPJ.Value:=FormatarCPFCNPJ(Valor('NFE_INTERMEDIADORCNPJ'));
  end;
  if (not Inserindo) or (Valor('NFE_INTERMEDIADORCAD')<>'') then
  DM.TBNfeNFE_INTERMEDIADORCAD.Value:=San(Valor('NFE_INTERMEDIADORCAD'),0);
  if SoNumeros(Valor('NFE_MODELO'))>0 then DM.TBNfeNFE_MODELO.Value:=SoNumeros(Valor('NFE_MODELO'));
  if SoNumeros(Valor('NFE_SERIE'))>0  then DM.TBNfeNFE_SERIE.Value:=SoNumeros(Valor('NFE_SERIE'));
  if (not Inserindo) or (Valor('NFE_BASEIRRF')<>'')  then DM.TBNfeNFE_BASEIRRF.Value:=Req.ContentFields.Field('NFE_BASEIRRF').AsExtended;
  if (not Inserindo) or (Valor('NFE_TOTALIRRF')<>'') then DM.TBNfeNFE_TOTALIRRF.Value:=Req.ContentFields.Field('NFE_TOTALIRRF').AsExtended;
end;

procedure CopiarCliente(DM: TDMFirenet; MudouCliente: Boolean);
//destinatario a partir do cadastro do cliente (DBEdit4Exit do FormNfe do Firenet). No Angus esses campos sao so leitura e sao copiados
//a cada gravacao da nota, para acompanhar o cadastro. Desconto do cliente e tabela de preco so quando o cliente muda (inclusao ou troca).
var Q: TFDQuery;

  procedure Copiar(Destino: TField; const Origem: String);
  begin
    Destino.AsVariant:=Q.FieldByName(Origem).AsVariant;
  end;

begin
  if DM.TBNfeNFE_CLIENTE.IsNull or (DM.TBNfeNFE_CLIENTE.Value=0) then Exit;
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select CLI_BAIRRO, CLI_CEP, CLI_CIDADE, CLI_CIDADECODIGO, CLI_TIPOPESSOA, CLI_CNPJ, CLI_CPF, CLI_COMPLEMENTO, CLI_DESCONTO, '+
                'CLI_ENDERECO, CLI_ESTADO, CLI_ESTADOCODIGO, CLI_FONE1, CLI_IDESTRANGEIRO, CLI_IE, CLI_NOME, CLI_NUMERO, CLI_PAIS, '+
                'CLI_PAISCODIGO, CLI_RG, CLI_SUFRAMA, CLI_TABELAPRECO from CLIENTES where CLI_CODIGO=:cliente';
    Q.ParamByName('cliente').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
    Q.Open;
    if Q.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');
    Copiar(DM.TBNfeNFE_BAIRRO,'CLI_BAIRRO');
    Copiar(DM.TBNfeNFE_CEP,'CLI_CEP');
    Copiar(DM.TBNfeNFE_CIDADE,'CLI_CIDADE');
    Copiar(DM.TBNfeNFE_CIDADECODIGO,'CLI_CIDADECODIGO');
    DM.TBNfeNFE_CNPJ.Clear;
    DM.TBNfeNFE_CPF.Clear;
    if Q.FieldByName('CLI_TIPOPESSOA').AsString='J' then Copiar(DM.TBNfeNFE_CNPJ,'CLI_CNPJ');
    if Q.FieldByName('CLI_TIPOPESSOA').AsString='F' then Copiar(DM.TBNfeNFE_CPF,'CLI_CPF');
    Copiar(DM.TBNfeNFE_COMPLEMENTO,'CLI_COMPLEMENTO');
    Copiar(DM.TBNfeNFE_ENDERECO,'CLI_ENDERECO');
    Copiar(DM.TBNfeNFE_ESTADO,'CLI_ESTADO');
    Copiar(DM.TBNfeNFE_ESTADOCODIGO,'CLI_ESTADOCODIGO');
    Copiar(DM.TBNfeNFE_FONE1,'CLI_FONE1');
    Copiar(DM.TBNfeNFE_IDESTRANGEIRO,'CLI_IDESTRANGEIRO');
    Copiar(DM.TBNfeNFE_IE,'CLI_IE');
    Copiar(DM.TBNfeNFE_NOME,'CLI_NOME');
    Copiar(DM.TBNfeNFE_NUMERO,'CLI_NUMERO');
    Copiar(DM.TBNfeNFE_PAIS,'CLI_PAIS');
    Copiar(DM.TBNfeNFE_PAISCODIGO,'CLI_PAISCODIGO');
    Copiar(DM.TBNfeNFE_RG,'CLI_RG');
    Copiar(DM.TBNfeNFE_SUFRAMA,'CLI_SUFRAMA');
    if MudouCliente then
    begin
      Copiar(DM.TBNfeNFE_DESCPORCCLIENTE,'CLI_DESCONTO');
      if not Q.FieldByName('CLI_TABELAPRECO').IsNull then Copiar(DM.TBNfeNFE_TABELAPRECO,'CLI_TABELAPRECO');
    end;
  finally
    Q.Free;
  end;
end;

procedure CopiarTransportadora(DM: TDMFirenet);
//dados da transportadora a partir do cadastro de fornecedores (DBEdit26Exit do FormNfe do Firenet); sem transportadora, limpa.
var Q: TFDQuery;

  procedure Copiar(Destino: TField; const Origem: String);
  begin
    Destino.AsVariant:=Q.FieldByName(Origem).AsVariant;
  end;

begin
  if DM.TBNfeNFE_TRANSPORTADORA.IsNull or (DM.TBNfeNFE_TRANSPORTADORA.Value=0) then
  begin
    DM.TBNfeNFE_TRANSPORTADORA.Clear;
    DM.TBNfeNFE_TRANSPCIDADE.Clear;
    DM.TBNfeNFE_TRANSPCNPJ.Clear;
    DM.TBNfeNFE_TRANSPCPF.Clear;
    DM.TBNfeNFE_TRANSPEMAIL.Clear;
    DM.TBNfeNFE_TRANSPENDERECO.Clear;
    DM.TBNfeNFE_TRANSPESTADO.Clear;
    DM.TBNfeNFE_TRANSPFONE.Clear;
    DM.TBNfeNFE_TRANSPIE.Clear;
    DM.TBNfeNFE_TRANSPNOME.Clear;
    Exit;
  end;
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select FOR_CIDADE, FOR_CNPJ, FOR_CPF, FOR_EMAIL, FOR_ENDERECO, FOR_ESTADO, FOR_FONE1, FOR_IE, FOR_NOME '+
                'from FORNECEDORES where FOR_CODIGO=:fornecedor';
    Q.ParamByName('fornecedor').AsInteger:=DM.TBNfeNFE_TRANSPORTADORA.Value;
    Q.Open;
    if Q.IsEmpty then
    raise Exception.Create('Transportadora não encontrada.');
    Copiar(DM.TBNfeNFE_TRANSPCIDADE,'FOR_CIDADE');
    Copiar(DM.TBNfeNFE_TRANSPCNPJ,'FOR_CNPJ');
    Copiar(DM.TBNfeNFE_TRANSPCPF,'FOR_CPF');
    Copiar(DM.TBNfeNFE_TRANSPEMAIL,'FOR_EMAIL');
    Copiar(DM.TBNfeNFE_TRANSPENDERECO,'FOR_ENDERECO');
    Copiar(DM.TBNfeNFE_TRANSPESTADO,'FOR_ESTADO');
    Copiar(DM.TBNfeNFE_TRANSPFONE,'FOR_FONE1');
    Copiar(DM.TBNfeNFE_TRANSPIE,'FOR_IE');
    Copiar(DM.TBNfeNFE_TRANSPNOME,'FOR_NOME');
  finally
    Q.Free;
  end;
end;

procedure GravarReformaItem(DM: TDMFirenet; Req: THorseRequest);
//campos da reforma tributaria que o usuario digita no item (abas IBS/CBS e IS do FormNfeItens do Firenet).
//Base, aliquotas efetivas e valores de IBS/CBS/IS sao calculados no BeforePost (CalcularTotaisNFeItens).

  procedure Inteiro(Field: TField; const Nome: String); //vazio grava nulo.
  begin
    if Trim(Req.ContentFields.Field(Nome).AsString)='' then Field.Clear else
    Field.AsInteger:=SoNumeros(Req.ContentFields.Field(Nome).AsString);
  end;

begin
  //IBS.
  DM.TBNfeItensNFI_ALIQIBSMUN.Value         :=Req.ContentFields.Field('NFI_ALIQIBSMUN').AsExtended;
  DM.TBNfeItensNFI_ALIQIBSMUNDIF.Value      :=Req.ContentFields.Field('NFI_ALIQIBSMUNDIF').AsExtended;
  DM.TBNfeItensNFI_ALIQIBSMUNRED.Value      :=Req.ContentFields.Field('NFI_ALIQIBSMUNRED').AsExtended;
  DM.TBNfeItensNFI_ALIQIBSUF.Value          :=Req.ContentFields.Field('NFI_ALIQIBSUF').AsExtended;
  DM.TBNfeItensNFI_ALIQIBSUFDIF.Value       :=Req.ContentFields.Field('NFI_ALIQIBSUFDIF').AsExtended;
  DM.TBNfeItensNFI_ALIQIBSUFRED.Value       :=Req.ContentFields.Field('NFI_ALIQIBSUFRED').AsExtended;
  DM.TBNfeItensNFI_ALIQIBSCREDPRES.Value    :=Req.ContentFields.Field('NFI_ALIQIBSCREDPRES').AsExtended;
  DM.TBNfeItensNFI_VALORIBSMUNDEV.Value     :=Req.ContentFields.Field('NFI_VALORIBSMUNDEV').AsExtended;
  DM.TBNfeItensNFI_VALORIBSUFDEV.Value      :=Req.ContentFields.Field('NFI_VALORIBSUFDEV').AsExtended;
  DM.TBNfeItensNFI_VALORIBSCREDPRES.Value   :=Req.ContentFields.Field('NFI_VALORIBSCREDPRES').AsExtended;
  DM.TBNfeItensNFI_VALORIBSCREDPRESSUS.Value:=Req.ContentFields.Field('NFI_VALORIBSCREDPRESSUS').AsExtended;
  Inteiro(DM.TBNfeItensNFI_IBSCREDITOPRES,'NFI_IBSCREDITOPRES');
  //CBS.
  DM.TBNfeItensNFI_ALIQCBS.Value            :=Req.ContentFields.Field('NFI_ALIQCBS').AsExtended;
  DM.TBNfeItensNFI_ALIQCBSDIF.Value         :=Req.ContentFields.Field('NFI_ALIQCBSDIF').AsExtended;
  DM.TBNfeItensNFI_ALIQCBSRED.Value         :=Req.ContentFields.Field('NFI_ALIQCBSRED').AsExtended;
  DM.TBNfeItensNFI_ALIQCBSCREDPRES.Value    :=Req.ContentFields.Field('NFI_ALIQCBSCREDPRES').AsExtended;
  DM.TBNfeItensNFI_VALORCBSDEV.Value        :=Req.ContentFields.Field('NFI_VALORCBSDEV').AsExtended;
  DM.TBNfeItensNFI_VALORCBSCREDPRES.Value   :=Req.ContentFields.Field('NFI_VALORCBSCREDPRES').AsExtended;
  DM.TBNfeItensNFI_VALORCBSCREDPRESSUS.Value:=Req.ContentFields.Field('NFI_VALORCBSCREDPRESSUS').AsExtended;
  Inteiro(DM.TBNfeItensNFI_CBSCREDITOPRES,'NFI_CBSCREDITOPRES');
  //classificacao tributaria: o CST sao os 3 primeiros digitos, como no Firenet.
  DM.TBNfeItensNFI_CLASSTRIBIBSCBS.Value    :=San(Req.ContentFields.Field('NFI_CLASSTRIBIBSCBS').AsString);
  DM.TBNfeItensNFI_CSTIBSCBS.Value          :=Copy(DM.TBNfeItensNFI_CLASSTRIBIBSCBS.Value,1,3);
  DM.TBNfeItensNFI_DFEREF.Value             :=San(Req.ContentFields.Field('NFI_DFEREF').AsString);
  Inteiro(DM.TBNfeItensNFI_DFEREFITEM,'NFI_DFEREFITEM');
  //IS.
  DM.TBNfeItensNFI_ALIQIS.Value             :=Req.ContentFields.Field('NFI_ALIQIS').AsExtended;
  DM.TBNfeItensNFI_ALIQISESP.Value          :=Req.ContentFields.Field('NFI_ALIQISESP').AsExtended;
  DM.TBNfeItensNFI_CLASSTRIBIS.Value        :=San(Req.ContentFields.Field('NFI_CLASSTRIBIS').AsString);
  DM.TBNfeItensNFI_CSTIS.Value              :=Copy(DM.TBNfeItensNFI_CLASSTRIBIS.Value,1,3);
end;

procedure ReordenarItens(DM: TDMFirenet; Venda: Integer);
begin
  //atualiza a sequencia dos itens.
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add(
    'merge into NFEITENS NFEITENS_DESTINO '+
    'using ( '+
    '  select '+
    '    RDB$DB_KEY as db_key, '+
    '    NFI_CODIGO, '+
    '    NFI_NOTA, '+
    '    row_number() over(partition by NFI_NOTA order by NFI_NOTA, NFI_CODIGO) as SEQ '+
    'from NFEITENS where NFI_NOTA=:codigo order by NFI_NOTA, NFI_CODIGO) NFEITENS_ORIGEM '+
    'on NFEITENS_DESTINO.RDB$DB_KEY = NFEITENS_ORIGEM.db_key '+
    'when matched then update set NFEITENS_DESTINO.NFI_SEQUENCIA = NFEITENS_ORIGEM.SEQ'
  );
  DM.Query1.ParamByName('codigo').AsInteger:=Venda;
  DM.Query1.ExecSQL;
  if DM.TRQuery1.Active then DM.TRQuery1.Commit; //com o AutoCommit, o ExecSQL ja pode ter encerrado a transacao.

  //atualiza o total de itens.
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add(
    'update NFE set NFE_SEQUENCIAITEM=(select max(NFI_SEQUENCIA) as SEQ from NFEITENS where NFI_NOTA=NFE_CODIGO) where NFE_CODIGO=:codigo'
  );
  DM.Query1.ParamByName('codigo').AsInteger:=Venda;
  DM.Query1.ExecSQL;
  if DM.TRQuery1.Active then DM.TRQuery1.Commit; //com o AutoCommit, o ExecSQL ja pode ter encerrado a transacao.
end;

function Status(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//status do servico da NFe na SEFAZ (ConsultaStatus2G da NFe_Util), como o ConsultarStatusDoServico1Click do Firenet: parametros da
//empresa (PAR_SIGLAWS, PAR_SIGLAUF, PAR_TIPOAMBIENTE, PAR_VERSAOXML e proxy) e o certificado da base (NomeCertificadoFlexDocs).
var
  Retorno: TJSONObject;
  DadosMsg, RetWS, MsgResultado: WideString;
  Certificado: String;
  Ambiente, I: Integer;
  U: NFe_Util_2G_Interface;
begin
  try
    FormMain.Logar(PrefixLog+'(status)');
    DM.AbrirEmpresaParametros;
    Certificado:=NomeCertificadoFlexDocs(DM);
    Ambiente:=StrToIntDef(Copy(Trim(DM.TBParametrosPAR_TIPOAMBIENTE.Value),1,1),2);
    DadosMsg:='';
    RetWS:='';
    MsgResultado:='';
    IniciarCOM;
    try
      U:=CoUtil.Create;
      try
        I:=U.ConsultaStatus2G(DM.TBParametrosPAR_SIGLAWS.Value,
                              DM.TBParametrosPAR_SIGLAUF.Value,
                              Ambiente,
                              Certificado,
                              DM.TBParametrosPAR_VERSAOXML.Value,
                              DadosMsg,
                              RetWS,
                              MsgResultado,
                              ProxyNFe(DM),
                              DM.TBParametrosPAR_PROXYUSER.Value,
                              DM.TBParametrosPAR_PROXYPASSWORD.Value);
      finally
        U:=nil;
      end;
    finally
      FinalizarCOM;
    end;
    FormMain.Logar(PrefixLog+'(status) '+IntToStr(I)+' '+String(MsgResultado));

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Consulta status retornou: '+String(MsgResultado));
    Retorno.AddPair('CODIGO',TJSONNumber.Create(I));
    if Ambiente=1 then
    Retorno.AddPair('AMBIENTE','PRODUÇÃO') else
    Retorno.AddPair('AMBIENTE','HOMOLOGAÇÃO');
    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(status) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg','Erro ao consultar status: '+ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function RecriarChave(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//NFE_CODIGO: recria a chave de acesso e o codigo numerico (Recriar Chave de Acesso do Firenet). Serve quando a data de emissao, a serie,
//o modelo ou o tipo de emissao mudaram depois da inclusao. Nao mexe em nota finalizada ou ja autorizada.
var
  Retorno, Usuario: TJSONObject;
  NFE_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(recriarchave) '+NFE_CODIGO.ToString);
    Usuario:=GetUserFromToken(Req);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Registro não encontrado.');
    if DM.TBNfeNFE_STATUS.Value='F' then
    raise Exception.Create('NFe já finalizada.');
    if Trim(DM.TBNfeNFE_PROTOCOLO.Value)<>'' then
    raise Exception.Create('NFe já autorizada para uso: a chave de acesso não pode mudar.');

    DM.TBNfe.Edit;
    CriarChaveNfe(DM);
    DM.TBNfeNFE_DTATUALIZACAO.Value:=Date;
    DM.TBNfeNFE_HRATUALIZACAO.Value:=Time;
    DM.TBNfeNFE_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBNfe.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBNfe.ToJSONObject);
    Result:=Retorno;

  except on ex:Exception do
    begin
      if DM.TBNfe.State in [dsEdit,dsInsert] then DM.TBNfe.Cancel;
      FormMain.Logar(PrefixLog+'(recriarchave) '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function AlterarCampo(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//NFE_CODIGO: alterna entre S e N o NFE_MOVIMENTAESTOQUE (movestoque), o NFE_MOVIMENTAFINANCEIRO (movfinanceiro) ou o NFE_MANUAL
//(manual), como no FormNfe do Firenet: so nota em aberto; o modo manual tambem exige a nota sem protocolo (a movimentacao pode mudar
//depois de autorizada, antes de finalizar). Devolve a nota como o visualizar.
var
  Retorno, Usuario: TJSONObject;
  NFE_CODIGO: Integer;
  Campo: TStringField;
begin
  Usuario:=nil;
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'('+Operacao+') '+NFE_CODIGO.ToString);
    Usuario:=GetUserFromToken(Req);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Nenhuma NFe selecionada.');
    if DM.TBNfeNFE_STATUS.Value<>'A' then
    raise Exception.Create('Esta NFe não está em aberto.');

    if Operacao='movestoque' then Campo:=DM.TBNfeNFE_MOVIMENTAESTOQUE else
    if Operacao='movfinanceiro' then Campo:=DM.TBNfeNFE_MOVIMENTAFINANCEIRO else
    begin
      if Trim(DM.TBNfeNFE_PROTOCOLO.Value)<>'' then
      raise Exception.Create('NFe já autorizada para uso. Proceda com a finalização.');
      Campo:=DM.TBNfeNFE_MANUAL;
    end;

    DM.TBNfe.Edit;
    if Campo.Value='S' then
    Campo.Value:='N' else
    Campo.Value:='S';
    DM.TBNfeNFE_DTATUALIZACAO.Value:=Date;
    DM.TBNfeNFE_HRATUALIZACAO.Value:=Time;
    DM.TBNfeNFE_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBNfe.Post;

    Result:=Visualizar(DM,Req); //o Req tem o NFE_CODIGO.

  except on ex:Exception do
    begin
      if DM.TBNfe.State in [dsEdit,dsInsert] then DM.TBNfe.Cancel;
      FormMain.Logar(PrefixLog+'('+Operacao+') '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Movimentos(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//NFE_CODIGO: contas a receber (receber) ou movimentacoes do estoque (estoque) geradas pela nota, como no FormNfe do Firenet (so nota
//fora de aberto). Contas a receber: REE_NUMDOCTO 'NFE-<codigo>/<parcela>'. Estoque: EST_NUMDOCTO 'NFE-<codigo>' (o que a finalizacao
//grava; o Firenet procurava so 'NFE-<codigo>/%' e nao achava nada).
var
  Retorno: TJSONObject;
  NFE_CODIGO: Integer;
  Documento: String;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'('+Operacao+') '+NFE_CODIGO.ToString);

    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Nenhuma nota selecionada.');
    if DM.TBNfeNFE_STATUS.Value='A' then
    raise Exception.Create('Nota não finalizada ou não cancelada.');
    Documento:='NFE-'+NFE_CODIGO.ToString;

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

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Retorno;
    DM.Query1.Close;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

procedure ConferirNfeAberta(DM: TDMFirenet);
begin
  //depois de autorizada (protocolo), finalizada, cancelada ou inutilizada, a NF-e nao pode mais ser alterada.
  if DM.TBNfeNFE_STATUS.Value='C' then
  raise Exception.Create('NF-e cancelada não pode ser alterada.');
  if DM.TBNfeNFE_STATUS.Value='I' then
  raise Exception.Create('NF-e inutilizada não pode ser alterada.');
  if DM.TBNfeNFE_STATUS.Value='F' then
  raise Exception.Create('NF-e finalizada não pode ser alterada.');
  if Trim(DM.TBNfeNFE_PROTOCOLO.Value)<>'' then
  raise Exception.Create('NF-e autorizada (com protocolo) não pode ser alterada.');
  if DM.TBNfeNFE_STATUS.Value<>'A' then
  raise Exception.Create('Esta NF-e não está em aberto.');
end;

end.