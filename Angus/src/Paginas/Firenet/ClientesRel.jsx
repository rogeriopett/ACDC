//Atualizacoes:
//2026.11.29 - Criado: relatorios de clientes do Firenet (ClientesRel, 13 relatorios rel01..rel13 do Phill).
//2026.11.29 - off() renomeada para desabilitar() (filtros que o relatorio escolhido nao usa).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, ATIVIDADES, CIDADES, LOCAIS, MAILINGS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import AtividadesLoc from '../../Componentes/Localizadores/AtividadesLoc';
import CidadesLoc from '../../Componentes/Localizadores/CidadesLoc';
import LocaisLoc from '../../Componentes/Localizadores/LocaisLoc';
import MailingsLoc from '../../Componentes/Localizadores/MailingsLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectEstados, selectMeses } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores  = { CLI_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaTelevendas  = { CLI_TELEVENDA: 'VEN_CODIGO', VEN_NOME2: 'VEN_NOME' };
const mapaAtividades  = { CLI_ATIVIDADE: 'ATI_CODIGO', ATI_DESCRICAO: 'ATI_DESCRICAO' };
const mapaCidades     = { CID_CODIGO: 'CID_CODIGO', CID_NOME: 'CID_NOME' };
const mapaMailings    = { CLI_MAILING: 'MAI_CODIGO', MAI_DESCRICAO: 'MAI_DESCRICAO' };
const mapaLocais      = { CLI_LOCAL: 'LCA_CODIGO', LCA_DESCRICAO: 'LCA_DESCRICAO' };

// mesma ordem do ClientesRel do Firenet. campos: filtros habilitados em cada relatorio (status, tipo e vendedor valem para todos).
const relatorios = [
    { value: 'rel01', label: '01 - Clientes por ramo de atividade',              campos: ['datas', 'atividade', 'cidade'] },
    { value: 'rel02', label: '02 - Clientes por cidade',                         campos: ['datas', 'cidade'] },
    { value: 'rel03', label: '03 - Clientes que nunca compraram',                campos: [] },
    { value: 'rel04', label: '04 - Clientes sem compras em um período',          campos: ['datainicial', 'atividade'] },
    { value: 'rel05', label: '05 - Clientes por mailing',                        campos: ['datas', 'mailing', 'televenda'] },
    { value: 'rel06', label: '06 - Clientes por local de trabalho',              campos: ['datas', 'local', 'televenda', 'estado'] },
    { value: 'rel07', label: '07 - Clientes por local de estudo',                campos: ['datas', 'local', 'televenda'] },
    { value: 'rel08', label: '08 - Clientes por estado',                         campos: ['datas', 'atividade', 'televenda', 'estado'] },
    { value: 'rel09', label: '09 - Clientes devedores acima do limite de crédito', campos: [] },
    { value: 'rel10', label: '10 - Clientes devedores a mais de x dias',         campos: ['dias'] },
    { value: 'rel11', label: '11 - Clientes aniversariantes por vendedor',       campos: ['datas', 'mes', 'atividade', 'cidade'] },
    { value: 'rel12', label: '12 - Classificação dos clientes',                  campos: [] },
    { value: 'rel13', label: '13 - Clientes com reposições',                     campos: [] },
];

const selectStatus = [
    { value: 'TODOS', label: 'TODOS' },
    { value: 'ATIVOS', label: 'ATIVOS' },
    { value: 'INATIVOS', label: 'INATIVOS' },
];

const selectTipoPessoa = [
    { value: 'TODOS', label: 'TODOS' },
    { value: 'FISICA', label: 'FÍSICA' },
    { value: 'JURIDICA', label: 'JURÍDICA' },
];

function ClientesRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/clientes', 'ClientesRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        CLI_STATUS: 'TODOS',
        CLI_TIPOPESSOA: 'TODOS',
        CLI_VENDEDOR: '', VEN_NOME: '',
        CLI_TELEVENDA: '', VEN_NOME2: '',
        CLI_ATIVIDADE: '', ATI_DESCRICAO: '',
        CID_CODIGO: '', CID_NOME: '',
        CLI_MAILING: '', MAI_DESCRICAO: '',
        CLI_LOCAL: '', LCA_DESCRICAO: '',
        CLI_ESTADOCODIGO: '',
        DIAS: '45',
        MES: String(new Date().getMonth() + 1),
    });

    const campos = (relatorios.find(item => item.value === filtros.CODIGO) || relatorios[0]).campos;
    const desabilitar = (campo) => !campos.includes(campo);
    const dataInicialDesabilitada = desabilitar('datas') && desabilitar('datainicial');

    function gerar() {
        const estado = selectEstados.find(item => item.value === filtros.CLI_ESTADOCODIGO);
        // op = rel01..rel13 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            CLI_STATUS: filtros.CLI_STATUS,
            CLI_TIPOPESSOA: filtros.CLI_TIPOPESSOA,
            CLI_VENDEDOR: filtros.CLI_VENDEDOR,
            VEN_NOME: filtros.VEN_NOME,
            CLI_TELEVENDA: desabilitar('televenda') ? '' : filtros.CLI_TELEVENDA,
            VEN_NOME2: desabilitar('televenda') ? '' : filtros.VEN_NOME2,
            CLI_ATIVIDADE: desabilitar('atividade') ? '' : filtros.CLI_ATIVIDADE,
            ATI_DESCRICAO: desabilitar('atividade') ? '' : filtros.ATI_DESCRICAO,
            CID_CODIGO: desabilitar('cidade') ? '' : filtros.CID_CODIGO,
            CID_NOME: desabilitar('cidade') ? '' : filtros.CID_NOME,
            CLI_MAILING: desabilitar('mailing') ? '' : filtros.CLI_MAILING,
            MAI_DESCRICAO: desabilitar('mailing') ? '' : filtros.MAI_DESCRICAO,
            CLI_LOCAL: desabilitar('local') ? '' : filtros.CLI_LOCAL,
            LCA_DESCRICAO: desabilitar('local') ? '' : filtros.LCA_DESCRICAO,
            CLI_ESTADOCODIGO: desabilitar('estado') ? '' : filtros.CLI_ESTADOCODIGO,
            ESD_NOME: desabilitar('estado') || !filtros.CLI_ESTADOCODIGO ? '' : estado?.label.substring(5),
            DIAS: filtros.DIAS || '0',
            MES: filtros.MES,
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Clientes" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label={filtros.CODIGO==='rel04' ? 'SEM COMPRAS DESDE' : 'CADASTRO INICIAL'} name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros} disabled={dataInicialDesabilitada}/>
                <PettFieldDate size="col-6" label="CADASTRO FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros} disabled={desabilitar('datas')}/>
                <PettFieldDrop size="col-6" label="STATUS" name="CLI_STATUS" value={filtros.CLI_STATUS} set={setFiltros} options={selectStatus}/>
                <PettFieldDrop size="col-6" label="TIPO PESSOA" name="CLI_TIPOPESSOA" value={filtros.CLI_TIPOPESSOA} set={setFiltros} options={selectTipoPessoa}/>
                <PettFieldDrop size="col-6" label="MÊS DE ANIVERSÁRIO" name="MES" value={filtros.MES} set={setFiltros} options={selectMeses} disabled={desabilitar('mes')}/>
                <PettFieldText size="col-6" label="DIAS EM ATRASO" name="DIAS" value={filtros.DIAS} set={setFiltros} keyfilter="int" disabled={desabilitar('dias')}/>

                <PettFieldLoc size="col-3" label="VENDEDOR" name="CLI_VENDEDOR" value={filtros.CLI_VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('vendedor')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)}/>
                <PettFieldText size="col-9" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="TELEVENDA" name="CLI_TELEVENDA" value={filtros.CLI_TELEVENDA} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('televenda')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaTelevendas)} disabled={desabilitar('televenda')}/>
                <PettFieldText size="col-9" label="NOME TELEVENDA" name="VEN_NOME2" value={filtros.VEN_NOME2} readOnly disabled/>

                <PettFieldLoc size="col-3" label="ATIVIDADE" name="CLI_ATIVIDADE" value={filtros.CLI_ATIVIDADE} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('atividade')} onBlur={(e) => localizar(ATIVIDADES, e.target.value, setFiltros, mapaAtividades)} disabled={desabilitar('atividade')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO ATIVIDADE" name="ATI_DESCRICAO" value={filtros.ATI_DESCRICAO} readOnly disabled/>

                <PettFieldLoc size="col-3" label="CIDADE" name="CID_CODIGO" value={filtros.CID_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('cidade')} onBlur={(e) => localizar(CIDADES, e.target.value, setFiltros, mapaCidades)} disabled={desabilitar('cidade')}/>
                <PettFieldText size="col-9" label="NOME CIDADE" name="CID_NOME" value={filtros.CID_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="MAILING" name="CLI_MAILING" value={filtros.CLI_MAILING} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('mailing')} onBlur={(e) => localizar(MAILINGS, e.target.value, setFiltros, mapaMailings)} disabled={desabilitar('mailing')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO MAILING" name="MAI_DESCRICAO" value={filtros.MAI_DESCRICAO} readOnly disabled/>

                <PettFieldLoc size="col-3" label="LOCAL" name="CLI_LOCAL" value={filtros.CLI_LOCAL} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('local')} onBlur={(e) => localizar(LOCAIS, e.target.value, setFiltros, mapaLocais)} disabled={desabilitar('local')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO LOCAL" name="LCA_DESCRICAO" value={filtros.LCA_DESCRICAO} readOnly disabled/>

                <PettFieldDrop size="col-12" label="ESTADO" name="CLI_ESTADOCODIGO" value={filtros.CLI_ESTADOCODIGO} set={setFiltros} options={selectEstados} disabled={desabilitar('estado')}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showLoc==='vendedor'}  onCloseModal={(data) => fecharLoc(data, mapaVendedores)}/>
        <VendedoresLoc showModal={showLoc==='televenda'} onCloseModal={(data) => fecharLoc(data, mapaTelevendas)}/>
        <AtividadesLoc showModal={showLoc==='atividade'} onCloseModal={(data) => fecharLoc(data, mapaAtividades)}/>
        <CidadesLoc    showModal={showLoc==='cidade'}    onCloseModal={(data) => fecharLoc(data, mapaCidades)}/>
        <MailingsLoc   showModal={showLoc==='mailing'}   onCloseModal={(data) => fecharLoc(data, mapaMailings)}/>
        <LocaisLoc     showModal={showLoc==='local'}     onCloseModal={(data) => fecharLoc(data, mapaLocais)}/>
    </>
}

export default ClientesRel;
