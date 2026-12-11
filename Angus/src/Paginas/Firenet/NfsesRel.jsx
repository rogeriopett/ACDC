//Atualizacoes:
//2026.12.11 - Criado: relatorio de NFS-e do Firenet (NfseRel: NFSe no periodo, op rel01 de firenet/nfses).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaClientes   = { CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };

// mesma ordem do NfseRel do Firenet (por enquanto um relatorio so).
const relatorios = [
    { value: 'rel01', label: '01 - NFSe no período' },
];

const selectStatus = [
    { value: 'TODAS', label: 'TODAS' },
    { value: 'ABERTAS', label: 'ABERTAS' },
    { value: 'FINALIZADAS', label: 'FINALIZADAS' },
    { value: 'CANCELADAS', label: 'CANCELADAS' },
];

function NfsesRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/nfses', 'NfsesRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        STATUS: 'TODAS',
        VENDEDOR: '', VEN_NOME: '',
        CLIENTE: '', CLI_NOME: '',
    });

    function gerar() {
        // op = rel01 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
            STATUS: filtros.STATUS,
            VENDEDOR: filtros.VENDEDOR,
            VEN_NOME: filtros.VEN_NOME,
            CLIENTE: filtros.CLIENTE,
            CLI_NOME: filtros.CLI_NOME,
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de NFS-e" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="EMISSÃO INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="EMISSÃO FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-12" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus}/>

                <PettFieldLoc size="col-3" label="CLIENTE" name="CLIENTE" value={filtros.CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('cliente')} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)}/>
                <PettFieldText size="col-9" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="VENDEDOR" name="VENDEDOR" value={filtros.VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('vendedor')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)}/>
                <PettFieldText size="col-9" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ClientesLoc   showModal={showLoc==='cliente'}  onCloseModal={(data) => fecharLoc(data, mapaClientes)}/>
        <VendedoresLoc showModal={showLoc==='vendedor'} onCloseModal={(data) => fecharLoc(data, mapaVendedores)}/>
    </>
}

export default NfsesRel;
