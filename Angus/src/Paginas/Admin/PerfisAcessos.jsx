//Atualizacoes:
//2026.11.29 - Criado: funcoes liberadas de um perfil de acesso (o perfil e aplicado ao usuario em Acessos do Usuario).
//2026.12.17 - Voltar para a empresa (/admin/empresas/:id), onde ficaram os perfis da empresa.
import { useContext, useEffect, useState } from 'react';
import { useParams } from 'react-router-dom';

import { PettButton } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import AcessosFuncoes from '../../Componentes/AcessosFuncoes';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import { tratarCatch } from '../../Funcoes';

function PerfisAcessos() {
    const { perfil_id } = useParams();
    const { logout } = useContext(AuthContext);
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(true);
    const [ perfil, setPerfil ] = useState({ PER_DESCRICAO: '', PER_EMPRESA: '', EMP_NOME: '' });

    // POST no /admin/perfis com o perfil da tela; devolve o response.data ou null (erro ja mostrado).
    async function postPerfis(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('PER_CODIGO', perfil_id || '');
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('admin/perfis', formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch('PerfisAcessos '+op, error, logout);
            return null;
        }
    }

    async function listar() {
        setCarregando(true);
        const dados = await postPerfis('funcoes');
        if (dados) setListagem(dados.msg);
        setCarregando(false);
    }

    async function getPerfil() {
        const dados = await postPerfis('visualizar');
        if (dados) setPerfil(dados.msg);
    }

    useEffect(() => {
        getPerfil();
        listar();
        //eslint-disable-next-line
    }, []);

    async function alterar(registro, valor) {
        const dados = await postPerfis('acesso', { FUNCAO: registro.FUN_CODIGO, ACESSO: valor });
        if (dados) {
            setListagem(atual => atual.map(item => item.FUN_CODIGO === registro.FUN_CODIGO ? { ...item, ACESSO: valor } : item));
        }
    }

    async function todos(valor) {
        const texto = valor === 'S' ? 'liberar todas as funções' : 'bloquear todas as funções';
        const confirmou = await PettMensagem.confirmar('Confirma?', 'Tem certeza que deseja '+texto+' deste perfil?');
        if (!confirmou) return;
        const dados = await postPerfis('todos', { ACESSO: valor });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            listar();
        }
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Funções do Perfil" linkBack={perfil.PER_EMPRESA ? '/admin/empresas/'+perfil.PER_EMPRESA : '/admin/empresas'}>
            <PettButton caption="Liberar Tudo"  icone="checkmark" click={() => todos('S')}/>
            <PettButton caption="Bloquear Tudo" icone="cancel"    click={() => todos('N')}/>
        </BarraOpcoes>
        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <p className="lead">Perfil: <strong>{perfil_id+' - '+perfil.PER_DESCRICAO}</strong> &nbsp; Empresa: <strong>{perfil.PER_EMPRESA+' - '+perfil.EMP_NOME}</strong></p>
            <Loading status={carregando}/>
            <PettIf condicional={!carregando}>
                <AcessosFuncoes listagem={listagem} alterar={alterar}/>
            </PettIf>
        </ColunaCentral>
        <Rodape />
    </>
}

export default PerfisAcessos;
