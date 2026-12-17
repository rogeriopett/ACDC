//Atualizacoes:
//2026.12.15 - Criado a partir do FormChamadas do Firenet (rota firenet/chamadas do Phill): lista de chamada de uma data do calendario
//             da turma, presenca de um aluno ou de todos, fechar/reabrir a chamada e fechar todas as chamadas da turma.
import { useContext, useEffect, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import Loading from '../../Componentes/Loading';
import { selectStatusMatricula } from '../../Combox';
import { formatarDataStr, tratarCatch } from '../../Funcoes';

const textoStatusMatricula = (rowData) => selectStatusMatricula.find((s) => s.value===rowData.MAT_STATUS)?.label ?? rowData.MAT_STATUS;

// props: showModal, calendario (CAL_CODIGO), turma (TUR_CODIGO), onCloseModal(alterou).
function Chamadas(props) {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ chamada, setChamada ] = useState(null);
    const [ carregando, setCarregando ] = useState(false);
    const [ alterou, setAlterou ] = useState(false);

    const fechada = chamada?.CAL_STATUSCHAMADA === 'F';
    const presentes = (chamada?.ALUNOS ?? []).filter((a) => a.CHA_PRESENCA==='P').length;

    useEffect(() => {
        if (props.showModal && props.calendario) executar('listar', {}, false);
        //eslint-disable-next-line
    },[props.showModal, props.calendario]);

    async function executar(op, campos, gravou = true) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CAL_CODIGO', props.calendario);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        if (op==='listar') setCarregando(true);
        try {
            const response = await Api.post('firenet/chamadas', formData);
            if (response.data.erro === 'S') throw response;
            if (typeof response.data.msg === 'object') setChamada(response.data.msg);
            if (gravou) setAlterou(true);
            return response.data.msg;
        } catch (error) {
            tratarCatch('Chamadas '+op, error, logout);
        } finally {
            setCarregando(false);
        }
    }

    async function fechar() {
        if (await PettMensagem.confirmar('Fechar chamada', `Fechar a chamada do encontro ${chamada.CAL_CONTADOR}, dia ${formatarDataStr(chamada.CAL_DATA)}?`))
            executar('fechar', {});
    }

    async function reabrir() {
        if (await PettMensagem.confirmar('Reabrir chamada', `Reabrir a chamada do encontro ${chamada.CAL_CONTADOR}, dia ${formatarDataStr(chamada.CAL_DATA)}?`))
            executar('reabrir', {});
    }

    async function fecharTodas() {
        if (!await PettMensagem.confirmar('Fechar todas', 'Fechar todas as chamadas desta turma?')) return;
        const msg = await executar('fechartodas', { TUR_CODIGO: props.turma });
        if (msg) {
            PettMensagem.sucesso('Chamadas', msg);
            executar('listar', {}, false);
        }
    }

    function sair() {
        props.onCloseModal(alterou);
        setAlterou(false);
        setChamada(null);
    }

    // o clique no switch nao pode chegar na linha.
    const bodyPresenca = (rowData) => (
        <div className="d-flex justify-content-center align-items-center" onClick={(e) => e.stopPropagation()}>
            <PettSwitch checked={rowData.CHA_PRESENCA==='P'} disabled={fechada || rowData.MAT_STATUS!=='A'}
                onChange={(e) => executar('presenca', { CHA_CODIGO: rowData.CHA_CODIGO, CHA_PRESENCA: e.value ? 'P' : 'X' })}/>
        </div>
    );

    return <>
        <PettModal show={props.showModal} size="lg" position="top" onHide={sair}
            title={chamada ? `Chamada - Encontro ${chamada.CAL_CONTADOR} - ${formatarDataStr(chamada.CAL_DATA)}` : 'Chamada'}>
            <Loading status={carregando}/>
            {chamada && <>
                <PettAlert variant={fechada ? 'orange' : 'blue'} className="mb-3">
                    {chamada.TUR_DESCRICAO} · {chamada.CAL_TIPO} · Chamada {fechada ? 'FECHADA' : 'ABERTA'} · {presentes} de {chamada.ALUNOS.length} presente(s)
                </PettAlert>
                <div className="box shadow-sm">
                    <PettButton caption="Presença a Todos" icone="checkmark" click={() => executar('presencatodos', {})} disabled={fechada}/>
                    <PettButton caption="Fechar Chamada"   icone="cancel"    click={fechar}  condicional={!fechada}/>
                    <PettButton caption="Reabrir Chamada"  icone="undo"      click={reabrir} condicional={fechada}/>
                    <PettButton caption="Fechar Todas"     icone="cancel"    click={fecharTodas}/>
                </div>
                <PettGrid className="mt-3" listagem={chamada.ALUNOS} emptyMessage="Nenhum aluno na chamada.">
                    <PettColumn field="CHA_MATRICULA" header="Matrícula" sortable></PettColumn>
                    <PettColumn field="CHA_CLIENTE" header="Cliente" sortable></PettColumn>
                    <PettColumn field="CLI_NOME" header="Aluno" sortable></PettColumn>
                    <PettColumn field="MAT_STATUS" header="Situação" body={textoStatusMatricula} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CHA_PRESENCA" header="Presente" body={bodyPresenca} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
            </>}
            <PettModal.Footer>
                <PettButton caption="Fechar" icone="cancel" click={sair}/>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Chamadas;
