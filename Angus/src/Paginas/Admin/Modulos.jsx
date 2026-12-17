//Atualizacoes:
//2026.12.10 - Criado: cadastro dos modulos do Angus (MODULOS do angus.fdb). Os itens do menu e as rotas do Phill ligados a um modulo
//             so valem para as empresas com o modulo habilitado (Empresas > Modulos da Empresa). So o admin (Runtime) altera.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import React, { useContext, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import { formatarDataStr2, tratarCatch } from '../../Funcoes';
import { selectAtivoInativo } from '../../Combox';

function Modulos() {
    const { logout } = useContext(AuthContext);
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(true);
    const vazio = { MOD_CODIGO: '', MOD_DESCRICAO: '', MOD_STATUS: 'A', NOVO: true };
    const [ modulo, setModulo ] = useState(vazio);
    const [ showModulo, setShowModulo ] = useState(false);

    // POST no /admin/modulos; devolve o response.data ou null (erro ja mostrado).
    async function postModulos(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('admin/modulos', formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch('Modulos '+op, error, logout);
            return null;
        }
    }

    async function listar() {
        setCarregando(true);
        const dados = await postModulos('listar');
        if (dados) setListagem(dados.msg);
        setCarregando(false);
    }

    useEffect(() => {
        listar();
        //eslint-disable-next-line
    }, []);

    function novo() {
        setModulo(vazio);
        setShowModulo(true);
    }

    function editar(registro) {
        setModulo({ MOD_CODIGO: registro.MOD_CODIGO, MOD_DESCRICAO: registro.MOD_DESCRICAO, MOD_STATUS: registro.MOD_STATUS, NOVO: false });
        setShowModulo(true);
    }

    async function salvar() {
        const { NOVO, ...campos } = modulo;
        const dados = await postModulos(NOVO ? 'inserir' : 'atualizar', campos);
        if (dados) {
            PettMensagem.sucesso('Yessss!', NOVO ? 'Módulo cadastrado. Habilite-o nas empresas em Empresas > Módulos da Empresa.' : 'Módulo atualizado.');
            setShowModulo(false);
            listar();
        }
    }

    async function excluir(registro) {
        const confirmou = await PettMensagem.confirmar('Confirma Exclusão?', 'Tem certeza que deseja excluir o módulo '+registro.MOD_DESCRICAO+'? Ele sai também das empresas que o têm habilitado.');
        if (!confirmou) return;
        const dados = await postModulos('excluir', { MOD_CODIGO: registro.MOD_CODIGO });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            listar();
        }
    }

    const opcoesRegistro = (registro) => (
        <div className="d-flex justify-content-center align-items-center gap-1">
            <Link to="" onClick={() => editar(registro)} title="Editar"><PettIcon name="pencil"/></Link>
            <Link to="" onClick={() => excluir(registro)} title="Excluir"><PettIcon name="trash"/></Link>
        </div>
    );

    const bodyStatus = (registro) => (
        <React.Fragment>
            <PettIf condicional={registro.MOD_STATUS==='A'}>
                <PettBadge variant="green">ATIVO</PettBadge>
            </PettIf>
            <PettIf condicional={registro.MOD_STATUS==='I'}>
                <PettBadge variant="red">INATIVO</PettBadge>
            </PettIf>
        </React.Fragment>
    );

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Módulos" linkBack="/">
            <PettButton caption="Novo" icone="plus" click={novo}/>
            <PettButton caption="Recarregar" icone="reset" click={listar}/>
        </BarraOpcoes>
        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <p className="text-muted">
                Os itens do menu e as rotas do Phill ligados a um módulo só aparecem e funcionam nas empresas que têm o módulo habilitado
                (Empresas &gt; Módulos da Empresa). Módulo inativo vale como desabilitado em todas.
            </p>
            <Loading status={carregando}/>
            <PettIf condicional={!carregando}>
                <PettGrid className="mt-3" listagem={listagem} emptyMessage="Nenhum módulo cadastrado.">
                    <PettColumn field="MOD_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="MOD_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="MOD_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMPRESAS" header="Empresas" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MENUS" header="Itens do Menu" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MOD_DTATUALIZACAO" header="Dt. Atualização" body={(registro) => formatarDataStr2(registro,'MOD_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="USU_APELIDO" header="Atualizado Por"></PettColumn>
                    <PettColumn body={opcoesRegistro} header="Opções" align="center" alignHeader="center"></PettColumn>
                </PettGrid>
            </PettIf>
        </ColunaCentral>
        <Rodape />

        <PettModal show={showModulo} title={modulo.NOVO ? 'Novo Módulo' : 'Editar Módulo'} size="lg" position="top" onHide={() => setShowModulo(false)}>
            <div className="row g-1">
                <PettFieldText size="col-3" label="CÓDIGO" name="MOD_CODIGO" value={String(modulo.MOD_CODIGO)} set={setModulo} keyfilter="int" readOnly={!modulo.NOVO} disabled={!modulo.NOVO}/>
                <PettFieldText size="col-6" label="DESCRIÇÃO" name="MOD_DESCRICAO" value={modulo.MOD_DESCRICAO} set={setModulo} upper={false}   />
                <PettFieldDrop size="col-3" label="STATUS" name="MOD_STATUS" value={modulo.MOD_STATUS} set={setModulo} options={selectAtivoInativo} disabled={modulo.NOVO}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowModulo(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Modulos;
