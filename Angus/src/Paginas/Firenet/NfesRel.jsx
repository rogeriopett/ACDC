//Atualizacoes:
//2026.12.03 - Criado: relatorios de NF-e do Firenet (NfeRel, 8 relatorios rel01..rel08 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, NATUREZAS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaClientes   = { CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaNaturezas  = { CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };

// mesma ordem do NfeRel do Firenet. filtros: os relatorios 07 e 08 nao usam status, vendedor, cliente e CFOP (o 07 nem o periodo).
const relatorios = [
    { value: 'rel01', label: '01 - NFe por status',                   filtros: true,  periodo: true },
    { value: 'rel02', label: '02 - NFe ordenado por código',          filtros: true,  periodo: true },
    { value: 'rel03', label: '03 - NFe com itens',                    filtros: true,  periodo: true },
    { value: 'rel04', label: '04 - NFe no período por CFOP',          filtros: true,  periodo: true },
    { value: 'rel05', label: '05 - NFe no período por CFOP dos itens', filtros: true, periodo: true },
    { value: 'rel06', label: '06 - Recibos de NFe',                   filtros: true,  periodo: true },
    { value: 'rel07', label: '07 - Verificação de numeração',         filtros: false, periodo: false },
    { value: 'rel08', label: '08 - Inutilizações no período',         filtros: false, periodo: true },
];

const selectStatus = [
    { value: 'TODAS', label: 'TODAS' },
    { value: 'ABERTAS', label: 'ABERTAS' },
    { value: 'FINALIZADAS', label: 'FINALIZADAS' },
    { value: 'CANCELADAS', label: 'CANCELADAS' },
    { value: 'INUTILIZADAS', label: 'INUTILIZADAS' },
];

function NfesRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/nfes', 'NfesRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        STATUS: 'TODAS',
        VENDEDOR: '', VEN_NOME: '',
        CLIENTE: '', CLI_NOME: '',
        CFOP: '', NAT_DESCRICAO: '',
    });

    const relatorio = relatorios.find(item => item.value === filtros.CODIGO) || relatorios[0];

    function gerar() {
        // op = rel01..rel08 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
            STATUS: relatorio.filtros ? filtros.STATUS : 'TODAS',
            VENDEDOR: relatorio.filtros ? filtros.VENDEDOR : '',
            VEN_NOME: relatorio.filtros ? filtros.VEN_NOME : '',
            CLIENTE: relatorio.filtros ? filtros.CLIENTE : '',
            CLI_NOME: relatorio.filtros ? filtros.CLI_NOME : '',
            CFOP: relatorio.filtros ? filtros.CFOP : '',
            NAT_DESCRICAO: relatorio.filtros ? filtros.NAT_DESCRICAO : '',
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de NF-e" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="EMISSÃO INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros} disabled={!relatorio.periodo}/>
                <PettFieldDate size="col-6" label="EMISSÃO FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros} disabled={!relatorio.periodo}/>
                <PettFieldDrop size="col-12" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus} disabled={!relatorio.filtros}/>

                <PettFieldLoc size="col-3" label="VENDEDOR" name="VENDEDOR" value={filtros.VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('vendedor')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)} disabled={!relatorio.filtros}/>
                <PettFieldText size="col-9" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="CLIENTE" name="CLIENTE" value={filtros.CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('cliente')} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)} disabled={!relatorio.filtros}/>
                <PettFieldText size="col-9" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label={filtros.CODIGO==='rel05' ? 'CFOP DO ITEM' : 'CFOP'} name="CFOP" value={filtros.CFOP} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('cfop')} onBlur={(e) => localizar(NATUREZAS, e.target.value, setFiltros, mapaNaturezas)} disabled={!relatorio.filtros}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO CFOP" name="NAT_DESCRICAO" value={filtros.NAT_DESCRICAO} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showLoc==='vendedor'} onCloseModal={(data) => fecharLoc(data, mapaVendedores)}/>
        <ClientesLoc   showModal={showLoc==='cliente'}  onCloseModal={(data) => fecharLoc(data, mapaClientes)}/>
        <NaturezasLoc  showModal={showLoc==='cfop'}     onCloseModal={(data) => fecharLoc(data, mapaNaturezas)}/>
    </>
}

export default NfesRel;
