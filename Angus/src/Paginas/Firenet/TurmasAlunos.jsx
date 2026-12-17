//Atualizacoes:
//2026.12.15 - Criado a partir do FormTurmasAlunos do Firenet (ops alunos e alunosstatus da rota firenet/turmas do Phill): matriculas
//             da turma e a troca do status de uma matricula (menu da linha) ou de todas (botao Alterar Todas).
//2026.12.15 - Colunas da media final e da media/conceito dos exercicios.
//2026.12.16 - Quantidade de alunos centralizada na vertical.
//2026.12.16 - O selectStatusMatricula passou a ter todos os status; os menus trocam so para A/B/D/P (alunosstatus do Phill).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMenuPop } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import Loading from '../../Componentes/Loading';
import { selectStatusMatricula } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

// status que a op alunosstatus aceita (cancelar e transferir sao do cadastro de Matriculas).
const statusAlteraveis = selectStatusMatricula.filter((s) => 'ABDP'.includes(s.value));

const textoStatus = (rowData) => selectStatusMatricula.find((s) => s.value===rowData.MAT_STATUS)?.label ?? rowData.MAT_STATUS;

// props: showModal, turma (TUR_CODIGO), titulo, onCloseModal(alterou).
function TurmasAlunos(props) {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ alunos, setAlunos ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ menuAluno, setMenuAluno ] = useState(null);
    const [ alterou, setAlterou ] = useState(false);

    useEffect(() => {
        if (props.showModal && props.turma) executar('alunos', {});
        //eslint-disable-next-line
    },[props.showModal, props.turma]);

    async function executar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('TUR_CODIGO', props.turma);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        setCarregando(true);
        try {
            const response = await Api.post('firenet/turmas', formData);
            if (response.data.erro === 'S') throw response;
            setAlunos(response.data.msg);
            if (op==='alunosstatus') setAlterou(true);
        } catch (error) {
            tratarCatch('TurmasAlunos '+op, error, logout);
        } finally {
            setCarregando(false);
        }
    }

    async function alterarTodas(status) {
        if (await PettMensagem.confirmar('Alterar todas', `Alterar o status de todas as matrículas da turma para ${status.label}?`))
            executar('alunosstatus', { MAT_CODIGO: '', MAT_STATUS: status.value });
    }

    function sair() {
        props.onCloseModal(alterou);
        setAlterou(false);
        setAlunos([]);
    }

    const colunaMenu = (r) => (
        <span onClick={(e) => e.stopPropagation()}>
            <PettMenuPop titulo={'Matrícula ' + r.MAT_CODIGO + ' - ' + (r.CLI_NOME ?? '')}
                aberto={menuAluno?.MAT_CODIGO === r.MAT_CODIGO} onAbrir={() => setMenuAluno(r)} onFechar={() => setMenuAluno(null)}
                itens={statusAlteraveis.map((s) => ({
                    rotulo: 'Alterar para ' + s.label,
                    disabled: r.MAT_STATUS===s.value,
                    onClick: () => executar('alunosstatus', { MAT_CODIGO: r.MAT_CODIGO, MAT_STATUS: s.value }),
                }))}/>
        </span>
    );

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title={props.titulo ?? 'Alunos da Turma'} onHide={sair}>
            <div className="box shadow-sm align-items-center">
                <PettButton caption="Alterar Todas" icone="pencil" disabled={alunos.length===0}
                    menu={statusAlteraveis.map((s) => ({ rotulo: s.label, onClick: () => alterarTodas(s) }))}/>
                <span className="ms-2">{alunos.length} aluno(s)</span>
            </div>
            <Loading status={carregando}/>
            <PettGrid className="mt-3" listagem={alunos} emptyMessage="Nenhuma matrícula nesta turma.">
                <PettColumn field="MAT_CODIGO" header="Matrícula" sortable></PettColumn>
                <PettColumn field="MAT_CLIENTE" header="Cliente" sortable></PettColumn>
                <PettColumn field="CLI_NOME" header="Aluno" sortable></PettColumn>
                <PettColumn field="MAT_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="MAT_APROVADO" header="Aprovado" sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="MAT_MEDIAFINAL" header="Média" sortable align="right" alignHeader="right"></PettColumn>
                <PettColumn field="MAT_MEDIAEXERCICIOS" header="Média Exerc." sortable align="right" alignHeader="right"></PettColumn>
                <PettColumn field="MAT_CONCEITOEXERCICIOS" header="Conceito" sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn header="" body={colunaMenu} align="center"></PettColumn>
            </PettGrid>
            <PettModal.Footer>
                <PettButton caption="Fechar" icone="cancel" click={sair}/>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default TurmasAlunos;
