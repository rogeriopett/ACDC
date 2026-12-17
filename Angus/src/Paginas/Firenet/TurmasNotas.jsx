//Atualizacoes:
//2026.12.15 - Criado a partir do FormAvaliacoesTurmas e do FormExerciciosTurmas do Firenet (ops notasavaliacao e notasexercicio da
//             rota firenet/turmas do Phill): uma avaliacao (tipo + nota e "compoe media" por aluno) ou um exercicio (descricao +
//             nota e revisao por aluno) para todos os alunos da turma. Aluno sem nota fica de fora.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import Loading from '../../Componentes/Loading';
import { selectStatusMatricula } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

const textoStatus = (rowData) => selectStatusMatricula.find((s) => s.value===rowData.MAT_STATUS)?.label ?? rowData.MAT_STATUS;

// props: showModal, turma (TUR_CODIGO), tipo ('avaliacao' | 'exercicio'), titulo, onCloseModal(alterou).
function TurmasNotas(props) {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const avaliacao = props.tipo === 'avaliacao';
    const [ alunos, setAlunos ] = useState([]);
    const [ tipos, setTipos ] = useState([]);
    const [ capa, setCapa ] = useState({ AVA_TIPO: '', EXE_DESCRICAO: '' });
    // notas por matricula: N_<MAT_CODIGO> (nota), R_<MAT_CODIGO> (revisao) e C_<MAT_CODIGO> (compoe media S/N).
    const [ notas, setNotas ] = useState({});
    const [ carregando, setCarregando ] = useState(false);
    const [ alterou, setAlterou ] = useState(false);

    useEffect(() => {
        if (props.showModal && props.turma) {
            carregarAlunos();
            if (avaliacao) carregarTipos();
        }
        //eslint-disable-next-line
    },[props.showModal, props.turma]);

    async function carregarAlunos() {
        const formData = new FormData();
        formData.set('op', 'alunos');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('TUR_CODIGO', props.turma);
        setCarregando(true);
        try {
            const response = await Api.post('firenet/turmas', formData);
            if (response.data.erro === 'S') throw response;
            setAlunos(response.data.msg);
            limparNotas(response.data.msg);
        } catch (error) {
            tratarCatch('TurmasNotas alunos', error, logout);
        } finally {
            setCarregando(false);
        }
    }

    async function carregarTipos() {
        const formData = new FormData();
        formData.set('op', 'listar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('pagina', 1);
        try {
            const response = await Api.post('firenet/avaliacoestipos', formData);
            if (response.data.erro === 'S') throw response;
            setTipos(response.data.msg.map((t) => ({ value: String(t.AVT_CODIGO), label: t.AVT_DESCRICAO })));
        } catch (error) {
            tratarCatch('TurmasNotas tipos', error, logout);
        }
    }

    function limparNotas(lista) {
        const inicial = {};
        lista.forEach((a) => {
            inicial['N_' + a.MAT_CODIGO] = '';
            inicial['R_' + a.MAT_CODIGO] = '';
            inicial['C_' + a.MAT_CODIGO] = 'S';
        });
        setNotas(inicial);
    }

    async function gravar() {
        const lista = alunos
            .filter((a) => String(notas['N_' + a.MAT_CODIGO] ?? '').trim() !== '')
            .map((a) => avaliacao
                ? { MAT_CODIGO: a.MAT_CODIGO, NOTA: notas['N_' + a.MAT_CODIGO], CONTAMEDIA: notas['C_' + a.MAT_CODIGO] }
                : { MAT_CODIGO: a.MAT_CODIGO, NOTA: notas['N_' + a.MAT_CODIGO], REVISAO: notas['R_' + a.MAT_CODIGO] });
        if (avaliacao && !capa.AVA_TIPO) { PettMensagem.aviso('Notas', 'Selecione o tipo de avaliação.'); return; }
        if (!avaliacao && !capa.EXE_DESCRICAO.trim()) { PettMensagem.aviso('Notas', 'Digite a descrição para as notas.'); return; }
        if (lista.length === 0) { PettMensagem.aviso('Notas', 'Nenhuma nota informada.'); return; }
        if (!await PettMensagem.confirmar('Cadastrar notas', `Confirma o cadastro de ${lista.length} nota(s)?`)) return;

        const formData = new FormData();
        formData.set('op', avaliacao ? 'notasavaliacao' : 'notasexercicio');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('TUR_CODIGO', props.turma);
        if (avaliacao) formData.set('AVA_TIPO', capa.AVA_TIPO);
        else formData.set('EXE_DESCRICAO', capa.EXE_DESCRICAO);
        formData.set('NOTAS', JSON.stringify(lista));
        try {
            PettMensagem.carregando('Gravando...', 'Aguarde...');
            const response = await Api.post('firenet/turmas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            setAlunos(response.data.msg);
            limparNotas(response.data.msg);
            setAlterou(true);
            if (response.data.aviso) PettMensagem.sucesso('Notas', response.data.aviso);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('TurmasNotas gravar', error, logout);
        }
    }

    function sair() {
        props.onCloseModal(alterou);
        setAlterou(false);
        setAlunos([]);
        setNotas({});
        setCapa({ AVA_TIPO: '', EXE_DESCRICAO: '' });
    }

    const colunaNota = (r) => (
        <PettFieldText size="col-12" label="NOTA" name={'N_' + r.MAT_CODIGO} value={notas['N_' + r.MAT_CODIGO] ?? ''} set={setNotas} keyfilter="num" length="6"/>
    );
    const colunaRevisao = (r) => (
        <PettFieldText size="col-12" label="NOTA" name={'R_' + r.MAT_CODIGO} value={notas['R_' + r.MAT_CODIGO] ?? ''} set={setNotas} keyfilter="num" length="6"/>
    );
    const colunaMedia = (r) => (
        <PettSwitch name={'C_' + r.MAT_CODIGO} value={notas['C_' + r.MAT_CODIGO] ?? 'S'} set={setNotas}/>
    );

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title={props.titulo ?? 'Notas'} onHide={sair}>
            <div className="row g-1 mb-1">
                {avaliacao
                    ? <PettFieldDrop size="col-lg-6 col-md-8 col-sm-12" label="TIPO DE AVALIAÇÃO" name="AVA_TIPO" value={capa.AVA_TIPO} set={setCapa} options={tipos}/>
                    : <PettFieldText size="col-lg-8 col-md-10 col-sm-12" label="DESCRIÇÃO" name="EXE_DESCRICAO" value={capa.EXE_DESCRICAO} set={setCapa} upper/>}
            </div>
            <Loading status={carregando}/>
            <PettGrid className="mt-2" listagem={alunos} emptyMessage="Nenhuma matrícula nesta turma.">
                <PettColumn field="MAT_CODIGO" header="Matrícula" sortable></PettColumn>
                <PettColumn field="CLI_NOME" header="Aluno" sortable></PettColumn>
                <PettColumn field="MAT_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn header="Nota" body={colunaNota}></PettColumn>
                {avaliacao
                    ? <PettColumn header="Compõe média" body={colunaMedia} align="center" alignHeader="center"></PettColumn>
                    : <PettColumn header="Revisão" body={colunaRevisao}></PettColumn>}
                {avaliacao
                    ? <PettColumn field="MAT_MEDIAFINAL" header="Média atual" sortable align="right" alignHeader="right"></PettColumn>
                    : <PettColumn field="MAT_MEDIAEXERCICIOS" header="Média atual" sortable align="right" alignHeader="right"></PettColumn>}
            </PettGrid>
            <PettModal.Footer>
                <PettButton caption="Gravar" icone="checkmark" click={gravar} disabled={alunos.length===0}/>
                <PettButton caption="Fechar" icone="cancel" click={sair}/>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default TurmasNotas;
