//Atualizacoes:
//2026.12.14 - Criada a partir do NfesInutilizadas: inutilizacao de faixa de numeros de NFC-e (FormNfceInutilizadas do Firenet, rota
//             firenet/nfceinutilizadas): cadastro da faixa (ano, serie, numeros e justificativa; modelo 65), localizar e Inutilizar na
//             SEFAZ. A faixa protocolada nao pode mais ser alterada nem excluida.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { formatarDataStr, formatarDataStr2, tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/nfceinutilizadas';

const pesquisaVazia = { FCI_CODIGO: '', NUMERO: '', FCI_JUSTIFICATIVA: '', FCI_PROTOCOLO: '', datainicial: '', datafinal: '' };

function NfcesInutilizadas() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem(ENDPOINT, 'NfcesInutilizadas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('NfcesInutilizadas', pesquisaVazia);
    const vazio = { FCI_CODIGO: '', FCI_ANO: '', FCI_MODELO: 65, FCI_SERIE: '', FCI_NUMINICIAL: '', FCI_NUMFINAL: '', FCI_JUSTIFICATIVA: '',
                    FCI_PROTOCOLO: '', FCI_PROTOCOLODH: '', FCI_DTCADASTRO: '' };

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: faixa,
        salvar,
        setOperacao,
        setRegistro: setFaixa,
        visualizar,
    } = useTabela(ENDPOINT, vazio, 'FCI_CODIGO', 'FCI_JUSTIFICATIVA');

    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(faixa, () => listar(pesquisa, true));
    const hEditar    = () => editar(faixa);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }
    // AfterInsert do Firenet: ano atual e modelo 65; serie vazia = a da NFC-e (PAR_NFCESERIE), preenchida pelo Phill.
    const hInserir   = () => inserir({ FCI_ANO: String(new Date().getFullYear()) });

    useEffect(() => {
        listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    }

    // InutilizarNFCe1Click do FormNfceInutilizadas.
    async function inutilizar() {
        const confirmou = await PettMensagem.confirmar('Inutilizar a faixa?', 'Os números ' + faixa.FCI_NUMINICIAL + ' a ' + faixa.FCI_NUMFINAL + ' (modelo ' + faixa.FCI_MODELO + ', série ' + faixa.FCI_SERIE + ') serão inutilizados na SEFAZ. Depois de protocolada, a faixa não pode mais ser alterada nem excluída.');
        if (!confirmou) return;
        PettMensagem.carregando('Processando...', 'Inutilizando a faixa na SEFAZ...');
        try {
            const formData = new FormData();
            formData.set('op', 'inutilizar');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('FCI_CODIGO', faixa.FCI_CODIGO);
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            const r = response.data.msg;
            setFaixa(r.REGISTRO);
            setListagem(prev => prev.map(item => item.FCI_CODIGO === r.REGISTRO.FCI_CODIGO ? { ...item, ...r.REGISTRO } : item));
            PettMensagem.sucesso('Faixa inutilizada', 'Protocolo: ' + r.PROTOCOLO + ' - ' + r.PROTOCOLODH);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfcesInutilizadas inutilizar', error, logout);
        }
    }

    const protocolada = !!faixa.FCI_PROTOCOLO;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Inutilização de Faixa de NFC-e" linkBack="/nfces">
            <PettButton caption="Localizar"  icone="search"      click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"        click={hInserir}         condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"       click={hExcluir}         condicional={operacao==="visualizar" && !protocolada}/>
            <PettButton caption="Editar"     icone="pencil"      click={hEditar}          condicional={operacao==="visualizar" && !protocolada}/>
            <PettButton caption="Salvar"     icone="checkmark"   click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Inutilizar na SEFAZ" icone="paper_plane" click={inutilizar} condicional={operacao==="visualizar" && !protocolada}/>
            <AtualizadoPor usuario={faixa.FCI_USUARIO} data={faixa.FCI_DTATUALIZACAO} hora={faixa.FCI_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="FCI_CODIGO" value={faixa.FCI_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="FCI_DTCADASTRO" value={formatarDataStr(faixa.FCI_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="ANO" name="FCI_ANO" value={faixa.FCI_ANO} set={setFaixa} keyfilter="int" length={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="MODELO" name="FCI_MODELO" value="65 - NFC-e" readOnly disabled/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="SÉRIE" name="FCI_SERIE" value={faixa.FCI_SERIE} set={setFaixa} keyfilter="int" length={3} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO INICIAL" name="FCI_NUMINICIAL" value={faixa.FCI_NUMINICIAL} set={setFaixa} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO FINAL" name="FCI_NUMFINAL" value={faixa.FCI_NUMFINAL} set={setFaixa} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-lg-8 col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="FCI_JUSTIFICATIVA" value={faixa.FCI_JUSTIFICATIVA} set={setFaixa} rows={2} maxLength={120} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO" name="FCI_PROTOCOLO" value={faixa.FCI_PROTOCOLO} readOnly disabled/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA/HORA PROTOCOLO" name="FCI_PROTOCOLODH" value={faixa.FCI_PROTOCOLODH} readOnly disabled/>
                    </div>
                    <PettIf condicional={operacao!=="visualizar"}>
                        <div className="small">A faixa pode ter no máximo 1000 números. Ela só é inutilizada na SEFAZ pelo botão Inutilizar na SEFAZ, depois de gravada.</div>
                    </PettIf>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CÓDIGO" name="FCI_CODIGO" value={pesquisa.FCI_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="NÚMERO DA NFC-E" name="NUMERO" value={pesquisa.NUMERO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="CADASTRO DE" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="CADASTRO ATÉ" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-6 col-sm-8" label="JUSTIFICATIVA" name="FCI_JUSTIFICATIVA" value={pesquisa.FCI_JUSTIFICATIVA} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="PROTOCOLO" name="FCI_PROTOCOLO" value={pesquisa.FCI_PROTOCOLO} set={setPesquisa} keyfilter="int"/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={(row) => visualizar(row.FCI_CODIGO)}>
                    <PettColumn field="FCI_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="FCI_DTCADASTRO" header="Cadastro" body={(row) => formatarDataStr2(row, 'FCI_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FCI_ANO" header="Ano" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FCI_MODELO" header="Modelo" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FCI_SERIE" header="Série" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FCI_NUMINICIAL" header="Inicial" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="FCI_NUMFINAL" header="Final" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="FCI_JUSTIFICATIVA" header="Justificativa"></PettColumn>
                    <PettColumn field="FCI_PROTOCOLO" header="Protocolo" body={(row) => row.FCI_PROTOCOLO ? row.FCI_PROTOCOLO : <PettBadge variant="orange" contador={false}>NÃO INUTILIZADA</PettBadge>} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FCI_USUARIO" header="Atualizado Por"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default NfcesInutilizadas;
