//Atualizacoes:
//2026.12.16 - Criada: inutilizacao de faixa de numeros de CT-e (FormConhecimentosInutilizados do Firenet, rota firenet/cteinutilizados):
//             cadastro da faixa (ano, serie, numeros e justificativa; modelo 57), localizar (filtros do
//             FormConhecimentosInutilizadosLoc) e Inutilizar na SEFAZ. A faixa protocolada nao pode mais ser alterada nem excluida.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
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

const ENDPOINT = 'firenet/cteinutilizados';

const pesquisaVazia = { CIN_CODIGO: '', NUMERO: '', CIN_JUSTIFICATIVA: '', CIN_PROTOCOLO: '', datainicial: '', datafinal: '' };

const vazio = { CIN_CODIGO: '', CIN_ANO: '', CIN_MODELO: 57, CIN_SERIE: '', CIN_NUMINICIAL: '', CIN_NUMFINAL: '', CIN_JUSTIFICATIVA: '',
                CIN_PROTOCOLO: '', CIN_PROTOCOLODH: '', CIN_DTCADASTRO: '' };

function CtesInutilizados() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem(ENDPOINT, 'CtesInutilizados listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('CtesInutilizados', pesquisaVazia);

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
    } = useTabela(ENDPOINT, vazio, 'CIN_CODIGO', 'CIN_JUSTIFICATIVA');

    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(faixa, () => listar(pesquisa, true));
    const hEditar    = () => editar(faixa);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    }

    // AfterInsert do Firenet: ano atual, modelo e serie do CT-e dos parametros (op parametros).
    async function hInserir() {
        const formData = new FormData();
        formData.set('op', 'parametros');
        formData.set('empresa', empresaSelecionada.value);
        try {
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            inserir(response.data.msg);
        } catch (error) {
            tratarCatch('CtesInutilizados parametros', error, logout);
        }
    }

    // InutilizarCTe1Click do FormConhecimentosInutilizados.
    async function inutilizar() {
        const confirmou = await PettMensagem.confirmar('Inutilizar a faixa?', 'Os números ' + faixa.CIN_NUMINICIAL + ' a ' + faixa.CIN_NUMFINAL + ' (modelo ' + faixa.CIN_MODELO + ', série ' + faixa.CIN_SERIE + ') serão inutilizados na SEFAZ. Depois de protocolada, a faixa não pode mais ser alterada nem excluída.');
        if (!confirmou) return;
        PettMensagem.carregando('Processando...', 'Inutilizando a faixa na SEFAZ...');
        try {
            const formData = new FormData();
            formData.set('op', 'inutilizar');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('CIN_CODIGO', faixa.CIN_CODIGO);
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            const r = response.data.msg;
            setFaixa(r.REGISTRO);
            setListagem(prev => prev.map(item => item.CIN_CODIGO === r.REGISTRO.CIN_CODIGO ? { ...item, ...r.REGISTRO } : item));
            if (r.PROTOCOLO) PettMensagem.sucesso('Faixa inutilizada', 'Protocolo: ' + r.PROTOCOLO + ' - ' + r.PROTOCOLODH);
            else PettMensagem.aviso('Faixa não inutilizada', r.CODIGO + ' - ' + r.MOTIVO);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('CtesInutilizados inutilizar', error, logout);
        }
    }

    const protocolada = !!faixa.CIN_PROTOCOLO;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Inutilização de Faixa de CT-e" linkBack="/ctes">
            <PettButton caption="Localizar"  icone="search"      click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"        click={hInserir}         condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"       click={hExcluir}         condicional={operacao==="visualizar" && !protocolada}/>
            <PettButton caption="Editar"     icone="pencil"      click={hEditar}          condicional={operacao==="visualizar" && !protocolada}/>
            <PettButton caption="Salvar"     icone="checkmark"   click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Inutilizar na SEFAZ" icone="paper_plane" click={inutilizar} condicional={operacao==="visualizar" && !protocolada}/>
            <AtualizadoPor usuario={faixa.CIN_USUARIO} data={faixa.CIN_DTATUALIZACAO} hora={faixa.CIN_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="CIN_CODIGO" value={faixa.CIN_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="CIN_DTCADASTRO" value={formatarDataStr(faixa.CIN_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="ANO" name="CIN_ANO" value={faixa.CIN_ANO} set={setFaixa} keyfilter="int" length={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="MODELO" name="CIN_MODELO" value={faixa.CIN_MODELO} readOnly disabled/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="SÉRIE" name="CIN_SERIE" value={faixa.CIN_SERIE} set={setFaixa} keyfilter="int" length={3} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO INICIAL" name="CIN_NUMINICIAL" value={faixa.CIN_NUMINICIAL} set={setFaixa} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO FINAL" name="CIN_NUMFINAL" value={faixa.CIN_NUMFINAL} set={setFaixa} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-lg-8 col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="CIN_JUSTIFICATIVA" value={faixa.CIN_JUSTIFICATIVA} set={setFaixa} rows={2} maxLength={255} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO" name="CIN_PROTOCOLO" value={faixa.CIN_PROTOCOLO} readOnly disabled/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA/HORA PROTOCOLO" name="CIN_PROTOCOLODH" value={faixa.CIN_PROTOCOLODH} readOnly disabled/>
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
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CÓDIGO" name="CIN_CODIGO" value={pesquisa.CIN_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="NÚMERO DO CT-E" name="NUMERO" value={pesquisa.NUMERO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="CADASTRO DE" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="CADASTRO ATÉ" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-6 col-sm-8" label="JUSTIFICATIVA" name="CIN_JUSTIFICATIVA" value={pesquisa.CIN_JUSTIFICATIVA} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="PROTOCOLO" name="CIN_PROTOCOLO" value={pesquisa.CIN_PROTOCOLO} set={setPesquisa} keyfilter="int"/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={(row) => visualizar(row.CIN_CODIGO)}>
                    <PettColumn field="CIN_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="CIN_DTCADASTRO" header="Cadastro" body={(row) => formatarDataStr2(row, 'CIN_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CIN_ANO" header="Ano" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CIN_MODELO" header="Modelo" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CIN_SERIE" header="Série" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CIN_NUMINICIAL" header="Inicial" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CIN_NUMFINAL" header="Final" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CIN_JUSTIFICATIVA" header="Justificativa"></PettColumn>
                    <PettColumn field="CIN_PROTOCOLO" header="Protocolo" body={(row) => row.CIN_PROTOCOLO ? row.CIN_PROTOCOLO : <PettBadge variant="yellow">NÃO INUTILIZADA</PettBadge>} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CIN_USUARIO" header="Atualizado Por"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default CtesInutilizados;
