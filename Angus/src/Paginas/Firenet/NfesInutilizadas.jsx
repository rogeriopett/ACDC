//Atualizacoes:
//2026.12.07 - Criada: inutilizacao de faixa de numeros de NF-e (FormNfeInutilizadas do Firenet, rota firenet/nfeinutilizadas):
//             cadastro da faixa (ano, modelo, serie, numeros e justificativa), localizar (filtros do FormNfeInutilizadasLoc) e
//             Inutilizar na SEFAZ. A faixa protocolada nao pode mais ser alterada nem excluida.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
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

const ENDPOINT = 'firenet/nfeinutilizadas';

const selectModelo = [
    { value: 55, label: '55 - NF-e' },
    { value: 65, label: '65 - NFC-e' },
];

const pesquisaVazia = { NIN_CODIGO: '', NUMERO: '', NIN_JUSTIFICATIVA: '', NIN_PROTOCOLO: '', datainicial: '', datafinal: '' };

function NfesInutilizadas() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem(ENDPOINT, 'NfesInutilizadas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('NfesInutilizadas', pesquisaVazia);
    const vazio = { NIN_CODIGO: '', NIN_ANO: '', NIN_MODELO: 55, NIN_SERIE: 1, NIN_NUMINICIAL: '', NIN_NUMFINAL: '', NIN_JUSTIFICATIVA: '',
                    NIN_PROTOCOLO: '', NIN_PROTOCOLODH: '', NIN_DTCADASTRO: '' };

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
    } = useTabela(ENDPOINT, vazio, 'NIN_CODIGO', 'NIN_JUSTIFICATIVA');

    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(faixa, () => listar(pesquisa, true));
    const hEditar    = () => editar(faixa);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }
    // AfterInsert do Firenet: ano atual, modelo 55 e serie 1.
    const hInserir   = () => inserir({ NIN_ANO: String(new Date().getFullYear()) });

    useEffect(() => {
        listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    }

    // InutilizarNFe1Click do FormNfeInutilizadas.
    async function inutilizar() {
        const confirmou = await PettMensagem.confirmar('Inutilizar a faixa?', 'Os números ' + faixa.NIN_NUMINICIAL + ' a ' + faixa.NIN_NUMFINAL + ' (modelo ' + faixa.NIN_MODELO + ', série ' + faixa.NIN_SERIE + ') serão inutilizados na SEFAZ. Depois de protocolada, a faixa não pode mais ser alterada nem excluída.');
        if (!confirmou) return;
        PettMensagem.carregando('Processando...', 'Inutilizando a faixa na SEFAZ...');
        try {
            const formData = new FormData();
            formData.set('op', 'inutilizar');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('NIN_CODIGO', faixa.NIN_CODIGO);
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            const r = response.data.msg;
            setFaixa(r.REGISTRO);
            setListagem(prev => prev.map(item => item.NIN_CODIGO === r.REGISTRO.NIN_CODIGO ? { ...item, ...r.REGISTRO } : item));
            PettMensagem.sucesso('Faixa inutilizada', 'Protocolo: ' + r.PROTOCOLO + ' - ' + r.PROTOCOLODH);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfesInutilizadas inutilizar', error, logout);
        }
    }

    const protocolada = !!faixa.NIN_PROTOCOLO;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Inutilização de Faixa de NF-e" linkBack="/nfes">
            <PettButton caption="Localizar"  icone="search"      click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"        click={hInserir}         condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"       click={hExcluir}         condicional={operacao==="visualizar" && !protocolada}/>
            <PettButton caption="Editar"     icone="pencil"      click={hEditar}          condicional={operacao==="visualizar" && !protocolada}/>
            <PettButton caption="Salvar"     icone="checkmark"   click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Inutilizar na SEFAZ" icone="paper_plane" click={inutilizar} condicional={operacao==="visualizar" && !protocolada}/>
            <AtualizadoPor usuario={faixa.NIN_USUARIO} data={faixa.NIN_DTATUALIZACAO} hora={faixa.NIN_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="NIN_CODIGO" value={faixa.NIN_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="NIN_DTCADASTRO" value={formatarDataStr(faixa.NIN_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="ANO" name="NIN_ANO" value={faixa.NIN_ANO} set={setFaixa} keyfilter="int" length={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-4 col-sm-4" label="MODELO" name="NIN_MODELO" value={faixa.NIN_MODELO} set={setFaixa} options={selectModelo} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="SÉRIE" name="NIN_SERIE" value={faixa.NIN_SERIE} set={setFaixa} keyfilter="int" length={3} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO INICIAL" name="NIN_NUMINICIAL" value={faixa.NIN_NUMINICIAL} set={setFaixa} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO FINAL" name="NIN_NUMFINAL" value={faixa.NIN_NUMFINAL} set={setFaixa} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-lg-8 col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="NIN_JUSTIFICATIVA" value={faixa.NIN_JUSTIFICATIVA} set={setFaixa} rows={2} maxLength={120} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO" name="NIN_PROTOCOLO" value={faixa.NIN_PROTOCOLO} readOnly disabled/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA/HORA PROTOCOLO" name="NIN_PROTOCOLODH" value={faixa.NIN_PROTOCOLODH} readOnly disabled/>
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
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CÓDIGO" name="NIN_CODIGO" value={pesquisa.NIN_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="NÚMERO DA NF-E" name="NUMERO" value={pesquisa.NUMERO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="CADASTRO DE" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="CADASTRO ATÉ" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-6 col-sm-8" label="JUSTIFICATIVA" name="NIN_JUSTIFICATIVA" value={pesquisa.NIN_JUSTIFICATIVA} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="PROTOCOLO" name="NIN_PROTOCOLO" value={pesquisa.NIN_PROTOCOLO} set={setPesquisa} keyfilter="int"/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={(row) => visualizar(row.NIN_CODIGO)}>
                    <PettColumn field="NIN_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="NIN_DTCADASTRO" header="Cadastro" body={(row) => formatarDataStr2(row, 'NIN_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NIN_ANO" header="Ano" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NIN_MODELO" header="Modelo" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NIN_SERIE" header="Série" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NIN_NUMINICIAL" header="Inicial" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="NIN_NUMFINAL" header="Final" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="NIN_JUSTIFICATIVA" header="Justificativa"></PettColumn>
                    <PettColumn field="NIN_PROTOCOLO" header="Protocolo" body={(row) => row.NIN_PROTOCOLO ? row.NIN_PROTOCOLO : <PettBadge variant="yellow">NÃO INUTILIZADA</PettBadge>} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NIN_USUARIO" header="Atualizado Por"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default NfesInutilizadas;
