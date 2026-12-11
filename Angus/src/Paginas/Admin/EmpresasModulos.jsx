//Atualizacoes:
//2026.12.10 - Criado: modulos habilitados na empresa (EMPRESASMODULOS), com uma chave por modulo. So o admin (Runtime) altera.
import React, { useContext, useEffect, useState } from 'react';
import { useParams } from 'react-router-dom';

import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import { formatarDataStr2, tratarCatch } from '../../Funcoes';

function EmpresasModulos() {
    const { empresa_id } = useParams();
    const { logout } = useContext(AuthContext);
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(true);
    const [ empresa, setEmpresa ] = useState({ EMP_NOME: '' });

    // POST no /admin/modulos; devolve o response.data ou null (erro ja mostrado).
    async function postModulos(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('EMPRESA', empresa_id || '');
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('admin/modulos', formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch('EmpresasModulos '+op, error, logout);
            return null;
        }
    }

    async function listar() {
        setCarregando(true);
        const dados = await postModulos('empresa');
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
            tratarCatch('EmpresasModulos empresa', error, logout);
        }
    }

    useEffect(() => {
        getEmpresa();
        listar();
        //eslint-disable-next-line
    }, []);

    async function alterar(registro, valor) {
        const dados = await postModulos('acesso', { MODULO: registro.MOD_CODIGO, ACESSO: valor });
        if (dados) setListagem(dados.msg);
    }

    const bodyAcesso = (registro) => (
        <div className="d-flex justify-content-center align-items-center">
            <PettSwitch checked={registro.ACESSO==='S'} onChange={(e) => alterar(registro, e.value===true ? 'S' : 'N')} />
        </div>
    );

    const bodyStatus = (registro) => (
        <React.Fragment>
            <PettIf condicional={registro.MOD_STATUS==='A'}>
                <span className="badge bg-success">ATIVO</span>
            </PettIf>
            <PettIf condicional={registro.MOD_STATUS==='I'}>
                <span className="badge bg-danger">INATIVO</span>
            </PettIf>
        </React.Fragment>
    );

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Módulos da Empresa" linkBack="/admin/empresas">
        </BarraOpcoes>
        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <p className="lead">Empresa: <strong>{empresa_id+' - '+empresa.EMP_NOME}</strong></p>
            <p className="text-muted">Os usuários da empresa veem a mudança no menu ao entrar de novo ou ao trocar de empresa.</p>
            <Loading status={carregando}/>
            <PettIf condicional={!carregando}>
                <div className="mx-auto" style={{ maxWidth: '1000px' }}>
                    <PettGrid className="mt-3 mb-5" listagem={listagem} stripedRows emptyMessage="Nenhum módulo cadastrado.">
                        <PettColumn field="MOD_CODIGO" header="Código"></PettColumn>
                        <PettColumn field="MOD_DESCRICAO" header="Módulo"></PettColumn>
                        <PettColumn field="MOD_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="EMM_DTATUALIZACAO" header="Dt. Atualização" body={(registro) => formatarDataStr2(registro,'EMM_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="USU_APELIDO" header="Atualizado Por"></PettColumn>
                        <PettColumn field="ACESSO" header="Habilitado" body={bodyAcesso} align="center" alignHeader="center" width={110}></PettColumn>
                    </PettGrid>
                </div>
            </PettIf>
        </ColunaCentral>
        <Rodape />
    </>
}

export default EmpresasModulos;
