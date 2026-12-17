//Atualizacoes:
//2026.12.07 - Nova empresa: mostra o aviso do Phill (empresa criada, ou empresa ja cadastrada com o pedido de acesso enviado ao
//             responsavel e pendente); imports na ordem padrao.
//2026.12.16 - Campo NOME CURTO PARA IDENTIFICACAO (EMP_NOMECURTO) abaixo da razao social; a empresa escolhida leva o nomecurto.
//2026.12.17 - CNPJ primeiro; na empresa nova e um PettFieldLoc que consulta o CNPJ (op consultarcnpj) e preenche a razao social.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import React, { useContext, useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../../Api';
import { AuthContext } from '../../../Contextos/Auth';
import ColunaCentral from '../../../Componentes/ColunaCentral';
import { formatarDataStr2, getFoneMask, soNumeros, tratarCatch } from '../../../Funcoes';
import Logo from "../../../Imagens/logo_runtime_color.svg";
import './MinhasEmpresas.css';

function MinhasEmpresas() {
    const navigate = useNavigate();
    const { logout, setarEmpresa, usuario } = useContext(AuthContext);
    //const { empresaSelecionada, usuarioEmpresas, setarEmpresa } = useContext(AuthContext);

    const [ carregando, setCarregando ] = useState(false);
    const [ cnpjConsultado, setCnpjConsultado ] = useState('');
    const [ consultandoCnpj, setConsultandoCnpj ] = useState(false);
    const [ enviando, setEnviando ] = useState(false);
    const [ listagem, setListagem ] = useState([]);
    const [ operacao, setOperacao ] = useState('inserir');
    const [ empresa, setEmpresa ] = useState({
        EMP_CNPJ: '',
        EMP_HASH: '',
        EMP_FONE1: '',
        EMP_NOME: '',
        EMP_NOMECURTO: '',
    });
    
    async function listar() {
        setCarregando(true);    
        var formData = new FormData();
        formData.set('op','listar');
        try {
            const response = await Api.post('usuario/empresas',formData);
            if (response.data.erro==='S') throw response;
            setListagem(response.data.msg);
            setCarregando(false);
        } catch (error) {
            tratarCatch('MinhasEmpresas listar',error,logout);
            setCarregando(false);
        }
    }
    
    useEffect(() => {
        setOperacao('');
        listar();
    },[]);

    function registroNulo() {
        setEmpresa({
            EMP_CNPJ: '',
            EMP_HASH: '',
            EMP_FONE1: '',
            EMP_NOME: '',
        EMP_NOMECURTO: '',
        });
    }

    function novo() {
        registroNulo();
        setCnpjConsultado('');
        setOperacao('inserir');
    }

    async function salvar() {
        setEnviando(true);
        const formData = new FormData();
        formData.set('op',operacao);
        formData.set('EMP_CNPJ',empresa.EMP_CNPJ ?? '');
        formData.set('EMP_CODIGO',empresa.EMP_HASH ?? '');
        formData.set('EMP_FONE1',empresa.EMP_FONE1 ?? '');
        formData.set('EMP_NOME',empresa.EMP_NOME ?? '');
        formData.set('EMP_NOMECURTO',empresa.EMP_NOMECURTO ?? '');
        try {
            const response = await Api.post('usuario/empresas',formData);
            if (response.data.erro==="S") throw response;
            // inserir: o Phill diz se a empresa foi criada ou se o acesso a uma empresa ja cadastrada ficou pendente.
            PettMensagem.sucesso('Yesss!', response.data.aviso || 'Dados salvos com sucesso.');
            setOperacao('listar');
            listar();
        } catch (error) {
            tratarCatch('MinhasEmpresas listar',error,logout);
        }
        setEnviando(false);
    }

    // consulta o CNPJ (op consultarcnpj, BrasilAPI pelo Phill) e preenche a razão social. Pela lupa sempre; ao sair do campo, só
    // quando o CNPJ mudou desde a última consulta.
    async function consultarCnpj(lupa) {
        const cnpj = soNumeros(empresa.EMP_CNPJ);
        if (cnpj.length!==14) {
            if (lupa) PettMensagem.aviso('Ooopss!','Digite o CNPJ completo.');
            return;
        }
        if (!lupa && cnpj===cnpjConsultado) return;
        setCnpjConsultado(cnpj);
        setConsultandoCnpj(true);
        const formData = new FormData();
        formData.set('op','consultarcnpj');
        formData.set('EMP_CNPJ',empresa.EMP_CNPJ);
        try {
            const response = await Api.post('usuario/empresas',formData);
            if (response.data.erro==='S') throw response;
            const dados = response.data.msg;
            setEmpresa(atual => ({ ...atual, EMP_NOME: dados.EMP_NOME || atual.EMP_NOME }));
            if (dados.CADASTRADA==='S')
                PettMensagem.info('Empresa já cadastrada','Esta empresa já está no sistema. Ao salvar, o seu pedido de acesso vai para o responsável por ela.');
            else if (dados.SITUACAO && dados.SITUACAO!=='ATIVA')
                PettMensagem.aviso('Atenção','Situação do CNPJ na Receita Federal: '+dados.SITUACAO+'.');
        } catch (error) {
            tratarCatch('MinhasEmpresas consultarCnpj',error,logout);
        }
        setConsultandoCnpj(false);
    }

    async function getRegistro(codigo) {
        setCarregando(true);
        var formData = new FormData();
        formData.set('op','visualizar');
        formData.set('EMP_CODIGO',codigo); //hash
        try {
            const response = await Api.post('usuario/empresas',formData);
            if (response.data.erro==='S') throw response;
            setEmpresa(response.data.msg);
            setCarregando(false);
        } catch (error) {
            setCarregando(false);
            setOperacao('listar');
            tratarCatch('MinhasEmpresas getRegistro',error,logout);
        }
    }

    async function editar(codigo) {
        getRegistro(codigo);
        setOperacao('atualizar');
    }

    function cancelar() {
        setOperacao('listar');
    }

    function excluir(item) {
        PettMensagem.aviso('Ooopss!','Função ainda não disponível. Entre em contato e solicite a exclusão.');
    }

    const onRowSelect = (event) => {
        const dados = event;
        if (dados.EMP_STATUS==='N') {
            PettMensagem.aviso('Oooopss!','Esta empresa ainda está em processo de criação.');
            return;
        }

        if (dados.USE_ACESSO==='P') {
            PettMensagem.aviso('Oooopss!','Seu acesso nesta empresa ainda está pendente de liberação.');
            return;
        }

        if (dados.EMP_STATUS==='A' && dados.USE_ACESSO==='S') {
            //const empresa={value: event.data.EMP_HASH, label: event.data.EMP_NOME}
            
            const empresaParaSelecionar = {
                value: dados.EMP_HASH,
                label: dados.EMP_NOME,
                nomecurto: dados.EMP_NOMECURTO || ''
            };
            setarEmpresa(empresaParaSelecionar);

            // const novasEmpresas = listagem.filter(item => item.EMP_STATUS==='A' && item.USE_ACESSO==='S').map(item => ({
            //     value: item.EMP_HASH,
            //     label: item.EMP_NOME,
            // }));

            //exemplo json empresa {"value":"cc37594137177b2621ae6e0f20999995","label":"DENTAL PLUS LTDA"}
            //exemplo json empresaS [{"value":"cc37594137177b2621ae6e0f20999995","label":"DENTAL PLUS LTDA"},{"value":"cc37594137177b2621ae6e0f20999995","label":"DENTAL PLUS LTDA"}]
            // setarEmpresa(empresa);
            // setarEmpresas(novasEmpresas);

            navigate('/');
        } 
    };

    const opcoesRegistro = (rowData) => {
        return (
            <React.Fragment>
                <Link to="" onClick={() => editar(rowData.EMP_HASH)} title="Editar"><PettIcon name="pencil"/></Link>
                <Link to="" onClick={() => excluir({ 'codigo': rowData.EMP_HASH, 'nome': rowData.EMP_NOME })} title="Excluir"><PettIcon name="trash"/></Link>
            </React.Fragment>
        );
    }

    const bodyStatus = (rowData) => {
        return (
            <React.Fragment>
                <PettIf condicional={rowData.EMP_STATUS==='A'}>
                    <PettBadge variant="green">ATIVA</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.EMP_STATUS==='I'}>
                    <PettBadge variant="red">INATIVA</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.EMP_STATUS==='N'}>
                    <PettBadge variant="blue">NOVA</PettBadge>
                </PettIf>
            </React.Fragment>
        );
    }

    const bodyAcesso = (rowData) => {
        return (
            <React.Fragment>
                <PettIf condicional={rowData.USE_ACESSO==='S'}>
                    <PettBadge variant="green">SIM</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.USE_ACESSO==='N'}>
                    <PettBadge variant="red">NÃO</PettBadge>
                </PettIf>                
                <PettIf condicional={rowData.USE_ACESSO==='P'}>
                    <PettBadge variant="yellow">EM ANÁLISE</PettBadge>
                </PettIf>                
            </React.Fragment>
        );
    }

    return <>
        <PettIf condicional={operacao==="atualizar"}>
            <div className="d-flex align-items-center text-center form-cadastro-container">
                <div className="form-cadastro w-100">
                    <a href={import.meta.env.VITE_URL_SITE}><img src={Logo} style={{maxWidth: '230px'}} className=""/></a>
                    <div className="row mt-3 g-1">
                        <h6 className="text-light mb-4">Editar Empresa</h6>
                        <PettFieldMask size="col-lg-12 col-md-12 col-sm-12" label="CNPJ" name="EMP_CNPJ" value={empresa.EMP_CNPJ} set={setEmpresa} required={true} mask="99.999.999/9999-99" readOnly disabled/>
                        <PettFieldText size="col-lg-12 col-md-12 col-sm-12" label="RAZÃO SOCIAL" name="EMP_NOME" value={empresa.EMP_NOME} set={setEmpresa} required={true} upper={false}/>
                        <PettFieldText size="col-lg-12 col-md-12 col-sm-12" label="NOME CURTO PARA IDENTIFICACAO" name="EMP_NOMECURTO" value={empresa.EMP_NOMECURTO} set={setEmpresa} length={50} upper={false}/>
                        <PettFieldMask size="col-lg-12 col-md-12 col-sm-12" label="FONE COM WHATSAPP" name="EMP_FONE1" value={empresa.EMP_FONE1} set={setEmpresa} required={true} mask={getFoneMask(empresa.EMP_FONE1)}/>
                    </div>

                    <div className="mb-5 mt-3">
                        { enviando
                            ? <PettButton className="w-100 mb-3" caption="Verificando..." icone="loading_white" variant="green" size="lg" disabled={true}/>
                            : <PettButton className="w-100 mb-3" caption="Salvar" icone="done_branco" click={salvar} variant="green" size="lg"/>
                        }
                        <PettButton className="w-100 mb-3" caption="Cancelar" icone="cancel_branco" click={cancelar} variant="red" size="lg"/>
                    </div>
                </div>
            </div>
        </PettIf>

        <PettIf condicional={operacao==="inserir"}>
            <div className="d-flex align-items-center text-center form-cadastro-container">
                <div className="form-cadastro w-100">
                    <a href={import.meta.env.VITE_URL_SITE}><img src={Logo} style={{maxWidth: '230px'}} className=""/></a>
                    <div className="row mt-3 g-1">
                        <h6 className="text-light mb-4">Nova Empresa</h6>
                        <PettFieldLoc size="col-lg-12 col-md-12 col-sm-12" label="CNPJ" name="EMP_CNPJ" value={empresa.EMP_CNPJ} set={setEmpresa} mask="99.999.999/9999-99" carregando={consultandoCnpj} onClick={() => consultarCnpj(true)} onBlur={() => consultarCnpj(false)}/>
                        <PettFieldText size="col-lg-12 col-md-12 col-sm-12" label="RAZÃO SOCIAL" name="EMP_NOME" value={empresa.EMP_NOME} set={setEmpresa} required={true} upper={false}/>
                        <PettFieldText size="col-lg-12 col-md-12 col-sm-12" label="NOME CURTO PARA IDENTIFICACAO" name="EMP_NOMECURTO" value={empresa.EMP_NOMECURTO} set={setEmpresa} length={50} upper={false}/>
                        <PettFieldMask size="col-lg-12 col-md-12 col-sm-12" label="FONE COM WHATSAPP" name="EMP_FONE1" value={empresa.EMP_FONE1} set={setEmpresa} required={true} mask={getFoneMask(empresa.EMP_FONE1)}/>
                    </div>

                    <div className="mb-5 mt-3">
                        { enviando
                            ? <PettButton className="w-100 mb-3" caption="Verificando..." icone="wait" animado variant="green" size="lg" disabled={true}/>
                            : <PettButton className="w-100 mb-3" caption="Salvar" icone="done_branco" click={salvar} variant="green" size="lg"/>
                        }
                        <PettButton className="w-100 mb-3" caption="Cancelar" icone="cancel_branco" click={cancelar} variant="red" size="lg"/>
                    </div>
                </div>
            </div>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container">

                <p className="lead mt-5">Minhas Empresas</p>Clique na empresa desejada para acessar o sistema. O cadastro e acesso à novas empresas deve passar por análise e, neste caso, é necessário aguardar.
                <div className="box shadow-sm d-flex justify-content-between mt-3">
                    <PettButton caption="Cadastrar Nova Empresa" icone="plus" click={novo} />
                    <PettButton caption="Sair" icone="exit_sign" click={logout} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="EMP_CNPJ" header="Cnpj" ></PettColumn>
                    <PettColumn field="EMP_NOME" header="Razão Social" sortable ></PettColumn>
                    <PettColumn field="EMP_FONE1" header="Fone" ></PettColumn>
                    <PettColumn field="EMP_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="USE_ACESSO" header="Acesso" body={bodyAcesso} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_DTCADASTRO" header="Dt. Cadastro" body={(rowData) => formatarDataStr2(rowData,'EMP_DTCADASTRO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'EMP_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn body={opcoesRegistro} header="Opções" exportable={false} align="center" alignHeader="center"></PettColumn>
                </PettGrid>

                <PettIf condicional={ carregando }>
                    <div className="container mb-5 text-center"><PettIcon name="runtime_spinner" size="32"/>Carregando...</div>
                </PettIf>

            </ColunaCentral>
        </PettIf>
    </>
}

export default MinhasEmpresas;