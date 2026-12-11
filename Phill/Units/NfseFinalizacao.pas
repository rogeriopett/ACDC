//Atualizacoes:
//2026.12.11 - Criada: finalizacao da NFS-e pelo Angus (rota firenet/nfses, op finalizar), port do FinalizarNota do FormNfse e do
//             FormNfseFinalizar do Firenet (contas a receber, fluxo de caixa da primeira parcela baixada e status F), e o estorno do
//             cancelamento (FormNfseCancelar: contas a receber em aberto canceladas e status C).
unit NfseFinalizacao;

//##############################################################################
// Trocas em relacao ao Firenet:                                               //
// - GerarReceber/GerarFluxoCaixa -> padroes da TBReceber (como no             //
//   NfeFinalizacao) e LancarFluxoCaixa (FuncoesFirenet do Phill); o vendedor  //
//   do caixa e o do usuario ou, sem ele, o da nota;                           //
// - as conferencias (condicao, conta, receita) sao feitas antes de gravar e   //
//   tudo fica numa transacao so (UsarTransacao do NfeFinalizacao);           //
// - o e-mail automatico (PAR_NFSEEMAILAUTOMATICO) nao foi portado: o envio   //
//   e pelo botao Enviar do Angus (op email).                                 //
//##############################################################################

interface

uses System.SysUtils, System.Classes, System.JSON, Horse, DataModFirenet;

function Finalizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

//usadas tambem pelo NfseEmissao (envio e cancelamento).
procedure FinalizarNfse(DM: TDMFirenet; Req: THorseRequest; Log: TStrings);
procedure EstornarNfse(DM: TDMFirenet; const Apelido: String; Log: TStrings);

implementation
uses System.DateUtils, Data.DB, FireDAC.Stan.Option, FireDAC.Comp.Client, DataSet.Serialize, Main, Funcoes, FuncoesFirenet,
     NfeFinalizacao, Firenet.Nfses;

const
  PrefixLog='NFSE.FINALIZACAO: ';

function Alinhar(const Texto: String; Tamanho: Integer; Direita: Boolean = False; Preenche: Char = ' '): String;
//AlignText do Firenet (corta se passar do tamanho).
begin
  Result:=Copy(Texto,1,Tamanho);
  while Length(Result)<Tamanho do
    if Direita then Result:=Preenche+Result else Result:=Result+Preenche;
end;

procedure GerarReceber(DM: TDMFirenet; const P: TParametrosFinalizacao; const NumDocto, Status: String; Conta, ParcelaNum,
  ParcelaQtde: Integer; Vencimento: TDate; Valor, ValorSemDesconto: Extended; const Apelido: String);
//GerarReceber do FuncoesFirenet do Firenet (chamado pelo FormNfseFinalizar), com os padroes do AfterInsert e do BeforePost da TBReceber.
//Status B = primeira parcela baixada na hora (pagamento no vencimento, que e a emissao). O representante e o vendedor da nota, como no
//Firenet.
begin
  DM.TBReceber.Close;
  DM.TBReceber.ParamByName('codigo').AsInteger:=-1;
  DM.TBReceber.Open;
  DM.TBReceber.Insert;
  try
    //AfterInsert da TBReceber do Firenet.
    DM.TBReceberREE_ACRESCIMOPORC.AsExtended:=0;
    DM.TBReceberREE_ACRESCIMOVALOR.AsExtended:=0;
    DM.TBReceberREE_DESCPORCVENCIMENTO.AsExtended:=0;
    DM.TBReceberREE_DTCADASTRO.AsDateTime:=Date;
    DM.TBReceberREE_HRCADASTRO.AsDateTime:=Time;
    DM.TBReceberREE_PORCJUROS.AsExtended:=P.JurosMensal;
    DM.TBReceberREE_VALORACESSORIAS.AsExtended:=0;
    //GerarReceber do Firenet.
    DM.TBReceberREE_CLIENTE.Value:=DM.TBNfseNFS_CLIENTE.Value;
    DM.TBReceberREE_CONTA.Value:=Conta;
    DM.TBReceberREE_DESCRICAO.AsString:='LANCAMENTO AUTOMATICO NFSE-'+IntToStr(DM.TBNfseNFS_CODIGO.Value);
    DM.TBReceberREE_DTEMISSAO.AsDateTime:=Date;
    DM.TBReceberREE_DTJUROSAPOS.AsDateTime:=Vencimento+P.DiasJurosApos;
    DM.TBReceberREE_DTVENCIMENTO.AsDateTime:=Vencimento;
    DM.TBReceberREE_NUMDOCTO.AsString:=NumDocto;
    DM.TBReceberREE_PARCELANUM.Value:=ParcelaNum;
    DM.TBReceberREE_PARCELAQTDE.Value:=ParcelaQtde;
    DM.TBReceberREE_RECEITA.Value:=P.ReceitaPadrao;
    if not DM.TBNfseNFS_VENDEDOR.IsNull then
    begin
      DM.TBReceberREE_VENDEDOR.Value:=DM.TBNfseNFS_VENDEDOR.Value;
      DM.TBReceberREE_REPRESENTANTE.Value:=DM.TBNfseNFS_VENDEDOR.Value;
    end;
    DM.TBReceberREE_STATUS.AsString:=Status;
    DM.TBReceberREE_TIPODOCTO.AsString:=DM.TBNfseNFS_FORMAPAGTO.Value;
    DM.TBReceberREE_VALOR.AsExtended:=Valor;
    DM.TBReceberREE_VALORSEMDESCONTO.AsExtended:=ValorSemDesconto;
    if (not DM.TBNfseNFS_VENDA.IsNull) and (DM.TBNfseNFS_VENDA.Value<>0) then
    DM.TBReceberREE_VENDA.Value:=DM.TBNfseNFS_VENDA.Value;
    if Status='B' then
    begin
      DM.TBReceberREE_TIPOBAIXA.AsString:='T';
      DM.TBReceberREE_VALORPAGO.AsExtended:=Valor;
      DM.TBReceberREE_DTPAGAMENTO.AsDateTime:=Vencimento;
      DM.TBReceberREE_BAIXADOPOR.AsString:=Apelido;
    end else
    DM.TBReceberREE_VALORPAGO.AsExtended:=0;
    //BeforePost da TBReceber do Firenet.
    DM.TBReceberREE_DTATUALIZACAO.AsDateTime:=Date;
    DM.TBReceberREE_HRATUALIZACAO.AsDateTime:=Time;
    DM.TBReceberREE_USUARIO.AsString:=Apelido;
    if Vencimento<Date then
    DM.TBReceberREE_DIASPRAZO.Value:=0 else
    DM.TBReceberREE_DIASPRAZO.Value:=DaysBetween(Vencimento,Date);
    if Status='B' then
    DM.TBReceberREE_DIASATRASO.Value:=0;
    DM.TBReceber.Post; //o codigo vem do GEN_RECEBER (RETURNING).
  except
    if DM.TBReceber.State in [dsInsert, dsEdit] then DM.TBReceber.Cancel;
    raise;
  end;
  DM.TBReceber.Close;
end;

procedure GerarFinanceiro(DM: TDMFirenet; const P: TParametrosFinalizacao; VendedorCaixa: Integer; const Apelido: String; Log: TStrings);
//FormShow do FormNfseFinalizar: contas a receber (mesma divisao das parcelas do SimularCondicaoNfse) e o fluxo de caixa da primeira
//parcela baixada. A NFS-e usa o valor liquido (NFS_VALORLIQUIDO), sem ST nem frete.
var
  ValorParcela, ValorParcelaSemDesconto, SomaParcelas, SomaParcelasSemDesconto, ValorTotal: Extended;
  ParcelaAtual, DiasPrimeiraParcela: Integer;
  Vencimento: TDate;
  A, M, D: Word;
  NumDocto, Documento, Linha: String;
begin
  if DM.TBNfseNFS_MOVIMENTAFINANCEIRO.Value<>'S' then
  begin
    Log.Add('SEM MOVIMENTAÇÃO FINANCEIRA.');
    Exit;
  end;
  Documento:='NFSE-'+IntToStr(DM.TBNfseNFS_CODIGO.Value);
  Log.Add('====================================================================================');
  Log.Add('GERANDO LANCAMENTOS NO CONTAS A RECEBER E FLUXO DE CAIXA...');
  Log.Add('====================================================================================');
  Log.Add('Condição: '+IntToStr(DM.TBNfseNFS_CONDICAO.Value)+' - '+DM.TBNfseCPG_DESCRICAO.Value);
  Log.Add('------------------------------------------------------------------------------------');
  Log.Add('Num docto   Parcela Vencimento          Valor              %  Status');

  ParcelaAtual:=0;
  DM.TBCondicoesItens.First;
  DiasPrimeiraParcela:=DM.TBCondicoesItensCPI_DIAS.Value;
  ValorTotal:=DM.TBNfseNFS_VALORLIQUIDO.AsExtended;
  SomaParcelas:=0;
  SomaParcelasSemDesconto:=0;
  while not DM.TBCondicoesItens.Eof do
  begin
    Inc(ParcelaAtual);
    //gera data de vencimento.
    if DM.TBCondicoesCPG_MENSAL.Value='S' then //condição com período mensal (30 dias).
    begin
      if (ParcelaAtual=1) and (DM.TBCondicoesItensCPI_DIAS.Value=0) then //primeira parcela com dias=0 é considerada entrada.
      Vencimento:=DM.TBNfseNFS_DTEMISSAO.Value else
      if DiasPrimeiraParcela=0 then
      Vencimento:=IncMonth(DM.TBNfseNFS_DTEMISSAO.Value,ParcelaAtual-1) else
      Vencimento:=IncMonth(DM.TBNfseNFS_DTEMISSAO.Value,ParcelaAtual);
    end else
    Vencimento:=DM.TBNfseNFS_DTEMISSAO.Value+DM.TBCondicoesItensCPI_DIAS.Value;
    if (DM.TBNfseNFS_DIAPREFERENCIAL.Value<>0) and (DM.TBCondicoesItensCPI_DIAS.Value>0) then
    begin
      DecodeDate(Vencimento,A,M,D);
      Vencimento:=EncodeDate(A,M,DM.TBNfseNFS_DIAPREFERENCIAL.Value);
    end;

    //checa se pode gerar o vencimento nos finais de semana ou somente dias úteis.
    if DM.TBCondicoesCPG_SOMENTEDIASUTEIS.Value='S' then
    begin
      if DayOfWeek(Vencimento)=1 then Vencimento:=Vencimento+1 else //domingo.
      if DayOfWeek(Vencimento)=7 then Vencimento:=Vencimento+2;     //sabado.
    end;

    //parcelas iguais se a divisao for exata; senao, a porcentagem do item da condicao.
    if (DM.TBCondicoesCPG_PARCELASIGUAIS.Value='S') and (Frac(ValorTotal / DM.TBCondicoesCPG_TOTALPARCELAS.Value)=0) then
    begin
      ValorParcela:=ValorTotal / DM.TBCondicoesCPG_TOTALPARCELAS.Value;
      ValorParcelaSemDesconto:=ValorTotal / DM.TBCondicoesCPG_TOTALPARCELAS.Value;
    end else
    begin
      ValorParcela:=(ValorTotal/100.00)*DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended;
      ValorParcelaSemDesconto:=(ValorTotal/100.00)*DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended;
    end;

    //adiciona valor do boleto.
    if DM.TBNfseNFS_FORMAPAGTO.Value='BOLETO' then
    begin
      ValorParcela:=ValorParcela+P.ValorBoleto;
      ValorParcelaSemDesconto:=ValorParcelaSemDesconto+P.ValorBoleto;
    end;

    ValorParcela:=Decimais(ValorParcela,2);
    ValorParcelaSemDesconto:=Decimais(ValorParcelaSemDesconto,2);
    SomaParcelas:=SomaParcelas+ValorParcela;
    SomaParcelasSemDesconto:=SomaParcelasSemDesconto+ValorParcela;

    //verifica o valor da ultima parcela.
    if ParcelaAtual=DM.TBCondicoesCPG_TOTALPARCELAS.Value then
    begin
      if SomaParcelas > DM.TBNfseNFS_VALORLIQUIDO.AsExtended then ValorParcela:=ValorParcela-(SomaParcelas-DM.TBNfseNFS_VALORLIQUIDO.AsExtended) else
      if SomaParcelas < DM.TBNfseNFS_VALORLIQUIDO.AsExtended then ValorParcela:=ValorParcela+(DM.TBNfseNFS_VALORLIQUIDO.AsExtended-SomaParcelas);
      if SomaParcelasSemDesconto > DM.TBNfseNFS_VALORLIQUIDO.AsExtended then ValorParcelaSemDesconto:=ValorParcelaSemDesconto-(SomaParcelasSemDesconto-DM.TBNfseNFS_VALORLIQUIDO.AsExtended) else
      if SomaParcelasSemDesconto < DM.TBNfseNFS_VALORLIQUIDO.AsExtended then ValorParcelaSemDesconto:=ValorParcelaSemDesconto+(DM.TBNfseNFS_VALORLIQUIDO.AsExtended-SomaParcelasSemDesconto);
    end;

    NumDocto:=Documento+'/'+Alinhar(IntToStr(ParcelaAtual),2,True,'0');
    Linha:=Alinhar(Documento,10)+'  '+Alinhar(IntToStr(ParcelaAtual),8)+FormatDateTime('dd"/"mm"/"yyyy',Vencimento)+
           Alinhar(Format('%m',[ValorParcela]),15,True)+Alinhar(Format('%8.2f',[DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended]),15,True);

    //gera os lancamentos no contas a receber.
    if (Vencimento=DM.TBNfseNFS_DTEMISSAO.Value) and (DM.TBCondicoesCPG_BAIXARPRIMEIRAPARC.Value='S') then
    begin
      GerarReceber(DM,P,NumDocto,'B',DM.TBCondicoesCPG_CONTA.Value,ParcelaAtual,DM.TBCondicoesCPG_TOTALPARCELAS.Value,
                   Vencimento,ValorParcela,ValorParcelaSemDesconto,Apelido);
      if not LancarFluxoCaixa(DM,ValorParcela,DM.TBCondicoesCPG_CONTA.Value,VendedorCaixa,DM.TBNfseNFS_CLIENTE.Value,0,
                              DM.TBNfseNFS_TOMNOME.Value,'','E','LANCAMENTO AUTOMATICO '+Documento,'NOTA FISCAL DE SERVICOS ELETRONICA',
                              DM.TBNfseNFS_FORMAPAGTO.Value,Documento,Apelido) then
      raise Exception.Create('Não foi possível lançar a parcela '+IntToStr(ParcelaAtual)+' no fluxo de caixa (conta '+
                             IntToStr(DM.TBCondicoesCPG_CONTA.Value)+').');
      Log.Add(Linha+'  BAIXADO');
    end else
    begin
      GerarReceber(DM,P,NumDocto,'A',DM.TBCondicoesCPG_CONTA.Value,ParcelaAtual,DM.TBCondicoesCPG_TOTALPARCELAS.Value,
                   Vencimento,ValorParcela,ValorParcelaSemDesconto,Apelido);
      Log.Add(Linha+'  ABERTO');
    end;

    DM.TBCondicoesItens.Next;
  end;
end;

procedure FinalizarNfse(DM: TDMFirenet; Req: THorseRequest; Log: TStrings);
//FinalizarNota do FormNfse + FormNfseFinalizar. A nota tem de estar aberta na TBNfse. Tudo numa transacao so: se uma etapa falhar,
//nada fica gravado. Usada pela op finalizar e pelo envio (EnviarNFSe1Click finaliza logo depois da autorizacao).
var
  VendedorCaixa, NFS_CODIGO: Integer;
  Apelido: String;
  P: TParametrosFinalizacao;
  Q: TFDQuery;
  Transacao: TFDTransaction;
begin
  NFS_CODIGO:=DM.TBNfseNFS_CODIGO.Value;
  Apelido:=ApelidoUsuario(Req);
  AbrirItens(DM);
  //checagens do FinalizarNota.
  if DM.TBNfseItens.IsEmpty then raise Exception.Create('Esta NFS-e ainda não tem itens.');
  DM.TBNfseItens.Close;
  if DM.TBNfseNFS_STATUS.Value='C' then raise Exception.Create('Esta NFS-e foi cancelada.');
  if DM.TBNfseNFS_STATUS.Value='F' then raise Exception.Create('NFS-e já finalizada.');
  if DM.TBNfseNFS_STATUS.Value='I' then raise Exception.Create('NFS-e já inutilizada.');
  if Trim(DM.TBNfseNFS_PROTOCOLO.Value)='' then raise Exception.Create('Esta NFS-e ainda não foi autorizada para uso.');
  if Trim(DM.TBNfseNFS_CHAVEACESSO.Value)='' then raise Exception.Create('Esta NFS-e ainda não foi autorizada para uso.');

  DM.AbrirEmpresaParametros;
  P:=LerParametros(DM);

  //conferencias antes de gravar (o Firenet so descobria no meio do processo).
  if DM.TBNfseNFS_MOVIMENTAFINANCEIRO.Value='S' then
  begin
    DM.TBCondicoes.Close;
    DM.TBCondicoes.ParamByName('codigo').AsInteger:=DM.TBNfseNFS_CONDICAO.Value;
    DM.TBCondicoes.Open;
    DM.TBCondicoesItens.Open;
    if DM.TBCondicoes.IsEmpty then raise Exception.Create('Condição de pagamento '+DM.TBNfseNFS_CONDICAO.AsString+' não encontrada.');
    if DM.TBCondicoesItens.IsEmpty then raise Exception.Create('A condição de pagamento '+DM.TBNfseNFS_CONDICAO.AsString+' não tem parcelas.');
    if DM.TBCondicoesCPG_TOTALPARCELAS.Value=0 then raise Exception.Create('A condição de pagamento '+DM.TBNfseNFS_CONDICAO.AsString+' está sem o total de parcelas.');
    if DM.TBCondicoesCPG_CONTA.Value=0 then raise Exception.Create('A condição de pagamento '+DM.TBNfseNFS_CONDICAO.AsString+' está sem a conta.');
    if P.ReceitaPadrao=0 then raise Exception.Create('Informe a receita padrão nos parâmetros (PAR_RECEITAPADRAO).');
  end;

  //vendedor do fluxo de caixa: o do usuario (DM.UsuarioVendedor no Firenet) ou o da nota.
  VendedorCaixa:=VendedorUsuario(DM,Req);
  if VendedorCaixa=0 then VendedorCaixa:=DM.TBNfseNFS_VENDEDOR.Value;

  Transacao:=TFDTransaction.Create(nil);
  try
    Transacao.Connection:=DM.FDConnection1;
    Transacao.Options.Isolation:=xiReadCommitted;
    UsarTransacao(DM,Transacao);
    Transacao.StartTransaction;
    try
      GerarFinanceiro(DM,P,VendedorCaixa,Apelido,Log);

      //finaliza a nota (so grava se ainda estiver em aberto: evita finalizar duas vezes em requisicoes simultaneas).
      Q:=NovaQuery(DM,Transacao);
      try
        Q.SQL.Text:='update NFSE set NFS_STATUS=:status, NFS_BAIXADATA=:baixadata, NFS_BAIXAPOR=:baixapor where NFS_CODIGO=:codigo and NFS_STATUS=''A''';
        Q.ParamByName('status').AsString:='F';
        Q.ParamByName('baixadata').AsDate:=Date;
        Q.ParamByName('baixapor').AsString:=Copy(Apelido,1,DM.TBNfseNFS_BAIXAPOR.Size);
        Q.ParamByName('codigo').AsInteger:=NFS_CODIGO;
        Q.ExecSQL;
        if Q.RowsAffected=0 then
        raise Exception.Create('A NFS-e não está mais em aberto (foi alterada por outro usuário).');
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

  Log.Add('====================================================================================');
  Log.Add('FIM DO PROCESSO...');
  FormMain.Logar(PrefixLog+NFS_CODIGO.ToString+' finalizada por '+Apelido);
  AbrirNfse(DM,NFS_CODIGO);
end;

function Finalizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op finalizar: NFS_CODIGO. Devolve {LOG (o texto do FormNfseFinalizar), NFSE (a nota com os itens)}.
var
  NFS_CODIGO: Integer;
  Log: TStringList;
  Retorno: TJSONObject;
begin
  Log:=TStringList.Create;
  try
    try
      NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
      FormMain.Logar(PrefixLog+'(finalizar) '+NFS_CODIGO.ToString);
      AbrirNfse(DM,NFS_CODIGO);
      FinalizarNfse(DM,Req,Log);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('LOG',Log.Text);
      Retorno.AddPair('NFSE',RegistroNfse(DM));
      Result:=RetornoOK(Retorno);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(finalizar) exception: '+ex.Message);
        if Log.Count>0 then
        Result:=RetornoErro(ex.Message+#13#10#13#10+'Nada foi gravado (a finalização foi desfeita). Etapas até o erro:'+#13#10+Log.Text) else
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Log.Free;
  end;
end;

procedure EstornarNfse(DM: TDMFirenet; const Apelido: String; Log: TStrings);
//FormShow do FormNfseCancelar: cancela as contas a receber em aberto da nota (NFSE-<codigo>/%), lista as ja baixadas (o estorno delas e
//manual) e muda o status da nota para C. Numa transacao so. A nota tem de estar aberta na TBNfse.
var
  NFS_CODIGO: Integer;
  Q: TFDQuery;
  Transacao: TFDTransaction;
  Documento: String;
begin
  NFS_CODIGO:=DM.TBNfseNFS_CODIGO.Value;
  Documento:='NFSE-'+IntToStr(NFS_CODIGO)+'/%';
  Transacao:=TFDTransaction.Create(nil);
  try
    Transacao.Connection:=DM.FDConnection1;
    Transacao.Options.Isolation:=xiReadCommitted;
    UsarTransacao(DM,Transacao); //TBReceber na mesma transacao.
    Transacao.StartTransaction;
    Q:=NovaQuery(DM,Transacao);
    try
      try
        if DM.TBNfseNFS_MOVIMENTAFINANCEIRO.Value='S' then
        begin
          Log.Add('====================================================================================');
          Log.Add('CANCELANDO CONTAS A RECEBER EM ABERTO...');
          Log.Add('====================================================================================');
          Q.SQL.Text:='select REE_CODIGO, REE_NUMDOCTO from RECEBER where REE_NUMDOCTO like :documento and REE_STATUS=''A'' order by REE_CODIGO';
          Q.ParamByName('documento').AsString:=Documento;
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

          Q.SQL.Text:='select REE_NUMDOCTO from RECEBER where REE_NUMDOCTO like :documento and REE_STATUS=''B'' order by REE_CODIGO';
          Q.ParamByName('documento').AsString:=Documento;
          Q.Open;
          if not Q.IsEmpty then
          begin
            Log.Add('');
            Log.Add('Os lançamentos abaixo já foram baixados.');
            Log.Add('Verifique e faça os estornos necessários manualmente.');
          end;
          while not Q.Eof do
          begin
            Log.Add('Verificar contas a receber numero '+Q.FieldByName('REE_NUMDOCTO').AsString);
            Q.Next;
          end;
          Q.Close;
          Log.Add('');
        end else
        Log.Add('SEM MOVIMENTAÇÃO FINANCEIRA...');

        Q.SQL.Text:='update NFSE set NFS_STATUS=''C'', NFS_USUARIO=:usuario, NFS_DTATUALIZACAO=:data, NFS_HRATUALIZACAO=:hora '+
                    'where NFS_CODIGO=:codigo';
        Q.ParamByName('usuario').AsString:=Copy(Apelido,1,DM.TBNfseNFS_USUARIO.Size);
        Q.ParamByName('data').AsDate:=Date;
        Q.ParamByName('hora').AsTime:=Time;
        Q.ParamByName('codigo').AsInteger:=NFS_CODIGO;
        Q.ExecSQL;

        Transacao.Commit;
      except
        if Transacao.Active then Transacao.Rollback;
        raise;
      end;
    finally
      Q.Free;
    end;
  finally
    UsarTransacao(DM,nil);
    Transacao.Free;
  end;
  Log.Add('====================================================================================');
  Log.Add('FIM DO PROCESSO...');
  AbrirNfse(DM,NFS_CODIGO);
end;

end.
