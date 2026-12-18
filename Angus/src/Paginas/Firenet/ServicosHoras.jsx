//Atualizacoes:
//2026.12.18 - Criado a partir do FormServicosHoras do Firenet (ops horainserir/horaatualizar/horaexcluir de firenet/servicos):
//             funcionario (vendedor), data, hora inicio e hora fim; o total e calculado no Phill. Devolve a OS atualizada.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, VENDEDORES } from '../../Hooks/useLocalizar';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, hoje, tratarCatch } from '../../Funcoes';

const mapaFuncionarios = { SEH_FUNCIONARIO: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// a hora vem do Phill como texto (hh:mm:ss ou data e hora): fica so hh:mm.
const lerHora = (valor) => {
    const achou = String(valor ?? '').match(/(\d{2}):(\d{2})/);
    return achou ? achou[1] + ':' + achou[2] : '';
};

function ServicosHoras(props) {
    const { showModal, onCloseModal, servico, hora } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ showFuncionariosLoc, setShowFuncionariosLoc ] = useState(false);
    const [ registro, setRegistro ] = useState({});

    const novo = !hora?.SEH_CODIGO;
    const podeAlterar = servico.SER_STATUS !== 'B';

    // hora existente: os dados da linha; nova: hoje e o tecnico da OS.
    useEffect(() => {
        if (!showModal) return;
        setRegistro(novo ? {
            SEH_CODIGO: '',
            SEH_FUNCIONARIO: servico.SER_TECNICO ? String(servico.SER_TECNICO) : '',
            VEN_NOME: servico.SER_TECNICO ? (servico.VEN_NOME ?? '') : '',
            SEH_DATA: formatarDataFb(hoje),
            SEH_HORAINICIO: '',
            SEH_HORAFIM: '',
        } : {
            ...hora,
            SEH_FUNCIONARIO: String(hora.SEH_FUNCIONARIO ?? ''),
            SEH_HORAINICIO: lerHora(hora.SEH_HORAINICIO),
            SEH_HORAFIM: lerHora(hora.SEH_HORAFIM),
        });
        //eslint-disable-next-line
    }, [showModal, hora]);

    async function enviar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('SER_CODIGO', servico.SER_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo] ?? '');
        try {
            const response = await Api.post('firenet/servicos', formData);
            if (response.data.erro === 'S') throw response;
            onCloseModal(response.data.msg);
        } catch (error) {
            tratarCatch('ServicosHoras ' + op, error, logout);
        }
    }

    const salvar = () => enviar(novo ? 'horainserir' : 'horaatualizar', {
        SEH_CODIGO: registro.SEH_CODIGO,
        SEH_FUNCIONARIO: registro.SEH_FUNCIONARIO,
        SEH_DATA: formatarDataFb(registro.SEH_DATA),
        SEH_HORAINICIO: registro.SEH_HORAINICIO,
        SEH_HORAFIM: registro.SEH_HORAFIM,
    });

    async function excluir() {
        if (!await PettMensagem.confirmar('Excluir hora?', 'Deseja excluir esta hora trabalhada?')) return;
        enviar('horaexcluir', { SEH_CODIGO: registro.SEH_CODIGO });
    }

    return <>
        <PettModal show={showModal} title={(novo ? 'Incluir hora na OS ' : 'Hora da OS ') + servico.SER_CODIGO} size="md" fechar={false}>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="FUNCIONÁRIO" name="SEH_FUNCIONARIO" value={registro.SEH_FUNCIONARIO} set={setRegistro} keyfilter="int" onClick={() => setShowFuncionariosLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setRegistro, mapaFuncionarios)} readOnly={!podeAlterar} disabled={!podeAlterar}/>
                <PettFieldText size="col-8" label="NOME FUNCIONÁRIO" name="VEN_NOME" value={registro.VEN_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-4" label="DATA" name="SEH_DATA" value={registro.SEH_DATA} set={setRegistro} readOnly={!podeAlterar} disabled={!podeAlterar}/>
                <PettFieldMask size="col-4" label="HORA INÍCIO" name="SEH_HORAINICIO" mask="99:99" value={registro.SEH_HORAINICIO} set={setRegistro} readOnly={!podeAlterar} disabled={!podeAlterar}/>
                <PettFieldMask size="col-4" label="HORA FIM" name="SEH_HORAFIM" mask="99:99" value={registro.SEH_HORAFIM} set={setRegistro} readOnly={!podeAlterar} disabled={!podeAlterar}/>
            </div>
            <PettIf condicional={!novo}>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-4" label="TOTAL HORAS" name="SEH_TOTALHORAS" value={lerHora(registro.SEH_TOTALHORAS)} readOnly disabled/>
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettIf condicional={podeAlterar && !novo}>
                        <PettButton caption="Excluir" icone="minus" click={excluir} className="me-auto"/>
                    </PettIf>
                    <PettIf condicional={podeAlterar}>
                        <PettButton caption="Salvar" icone="checkmark" click={salvar}/>
                    </PettIf>
                    <PettButton caption={podeAlterar ? 'Cancelar' : 'Fechar'} icone="cancel" click={() => onCloseModal(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showFuncionariosLoc} onCloseModal={(data) => { selecionar(data, setRegistro, mapaFuncionarios); setShowFuncionariosLoc(false); }}/>
    </>
}

export default ServicosHoras;
