//Atualizacoes:
//2026.11.29 - Criado: perfis de acesso da empresa (cadastro e link para as funcoes de cada perfil).
import React, { useContext, useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';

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

function EmpresasPerfis() {
    const { empresa_id } = useParams();
    const { logout } = useContext(AuthContext);
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(true);
    const [ empresa, setEmpresa ] = useState({ EMP_NOME: '' });
    const vazio = { PER_CODIGO: '', PER_DESCRICAO: '', PER_STATUS: 'A' };
    const [ perfil, setPerfil ] = useState(vazio);
    const [ showPerfil, setShowPerfil ] = useState(false);

    // POST no /admin/perfis; devolve o response.data ou null (erro ja mostrado).
    async function postPerfis(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('admin/perfis', formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch('EmpresasPerfis '+op, error, logout);
            return null;
        }
    }

    async function listar() {
        setCarregando(true);
        const dados = await postPerfis('listar', { EMPRESA: empresa_id });
        if (dados) setListagem(dados.msg);
        setCarregando(false);
    }

    async function getEmpresa() {
        const formData = new FormData();
        formData.set('op', 'visualizar');
        formData.set('EMP_CODIGO', empresa_id || '');
        try {
            const response = await Api.post('admin/empresas', formData);
            if (response.data.erro === 'S') throw response;
            setEmpresa({ EMP_NOME: response.data.msg.EMP_NOME });
        } catch (error) {
            tratarCatch('EmpresasPerfis empresa', error, logout);
        }
    }

    useEffect(() => {
        getEmpresa();
        listar();
        //eslint-disable-next-line
    }, []);

    function novo() {
        setPerfil(vazio);
        setShowPerfil(true);
    }

    function editar(registro) {
        setPerfil({ PER_CODIGO: registro.PER_CODIGO, PER_DESCRICAO: registro.PER_DESCRICAO, PER_STATUS: registro.PER_STATUS });
        setShowPerfil(true);
    }

    async function salvar() {
        const dados = perfil.PER_CODIGO
            ? await postPerfis('atualizar', perfil)
            : await postPerfis('inserir', { PER_EMPRESA: empresa_id, PER_DESCRICAO: perfil.PER_DESCRICAO });
        if (dados) {
            PettMensagem.sucesso('Yessss!', perfil.PER_CODIGO ? 'Perfil atualizado.' : 'Perfil cadastrado. Marque as funções dele em Acessos.');
            setShowPerfil(false);
            listar();
        }
    }

    async function excluir(registro) {
        const confirmou = await PettMensagem.confirmar('Confirma Exclusão?', 'Tem certeza que deseja excluir o perfil '+registro.PER_DESCRICAO+'? Os usuários que já receberam o perfil não mudam.');
        if (!confirmou) return;
        const dados = await postPerfis('excluir', { PER_CODIGO: registro.PER_CODIGO });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            listar();
        }
    }

    const opcoesRegistro = (registro) => (
        <div className="d-flex justify-content-center align-items-center gap-1">
            <Link to={'/admin/perfisacessos/'+registro.PER_CODIGO} title="Funções do Perfil"><PettIcon name="key_security"/></Link>
            <Link to="" onClick={() => editar(registro)} title="Editar"><PettIcon name="pencil"/></Link>
            <Link to="" onClick={() => excluir(registro)} title="Excluir"><PettIcon name="trash"/></Link>
        </div>
    );

    const bodyStatus = (registro) => (
        <React.Fragment>
            <PettIf condicional={registro.PER_STATUS==='A'}>
                <span className="badge bg-success">ATIVO</span>
            </PettIf>
            <PettIf condicional={registro.PER_STATUS==='I'}>
                <span className="badge bg-danger">INATIVO</span>
            </PettIf>
        </React.Fragment>
    );

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Perfis de Acesso da Empresa" linkBack="/admin/empresas">
            <PettButton caption="Novo" icone="plus" click={novo}/>
        </BarraOpcoes>
        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <p className="lead">Empresa: <strong>{empresa_id+' - '+empresa.EMP_NOME}</strong></p>
            <Loading status={carregando}/>
            <PettIf condicional={!carregando}>
                <PettGrid className="mt-4" listagem={listagem} emptyMessage="Nenhum perfil cadastrado.">
                    <PettColumn field="PER_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="PER_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="PER_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="PER_DTATUALIZACAO" header="Dt. Atualização" body={(registro) => formatarDataStr2(registro,'PER_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="PER_USUARIO" header="Atualizado Por"></PettColumn>
                    <PettColumn body={opcoesRegistro} header="Opções" align="center" alignHeader="center"></PettColumn>
                </PettGrid>
            </PettIf>
        </ColunaCentral>
        <Rodape />

        <PettModal show={showPerfil} title={perfil.PER_CODIGO ? 'Editar Perfil' : 'Novo Perfil'} size="lg" position="top" onHide={() => setShowPerfil(false)}>
            <div className="row g-1">
                <PettFieldText size="col-9" label="DESCRIÇÃO" name="PER_DESCRICAO" value={perfil.PER_DESCRICAO} set={setPerfil} upper/>
                <PettFieldDrop size="col-3" label="STATUS" name="PER_STATUS" value={perfil.PER_STATUS} set={setPerfil} options={selectAtivoInativo} disabled={!perfil.PER_CODIGO}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowPerfil(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default EmpresasPerfis;
