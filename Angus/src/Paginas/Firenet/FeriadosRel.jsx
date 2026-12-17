//Atualizacoes:
//2026.12.15 - Criado: relatorio de feriados do Firenet (FeriadosRel: feriados do periodo, op=relatorio do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useRelatorio } from '../../Hooks/useRelatorio';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

function FeriadosRel(props) {
    const { showModal, onCloseModal } = props;
    const { imprimir } = useRelatorio('firenet/feriados', 'FeriadosRel imprimir');
    // o FeriadosRel do Firenet abre com o mes atual.
    const [ filtros, setFiltros ] = useState({
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
    });

    function gerar() {
        imprimir({
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
        });
    }

    return <>
        <PettModal show={showModal} title="Feriados" fechar={false} size="sm">
            <div className="row g-1">
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default FeriadosRel;
