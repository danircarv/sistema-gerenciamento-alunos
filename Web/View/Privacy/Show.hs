module Web.View.Privacy.Show where
import Web.View.Prelude

-- | Aviso de privacidade (LGPD, art. 9º): o que o sistema guarda, para quê,
-- quem vê, por quanto tempo e como o titular exerce os direitos do art. 18.
data ShowView = ShowView

instance View ShowView where
    html ShowView = [hsx|
        <div class="col-lg-9">
            <h1>Como o sistema trata os dados pessoais</h1>
            <p class="lead">Este aviso segue a Lei Geral de Proteção de Dados (Lei 13.709/2018). Ele diz quais dados o sistema guarda, para quê, quem tem acesso e como pedir uma cópia ou a anonimização.</p>

            <h2 class="h5 mt-4">Quem responde pelos dados</h2>
            <p>A escola que usa o sistema é a controladora dos dados. Pedidos sobre dados pessoais são feitos na secretaria, que os encaminha ao encarregado de proteção de dados da escola (art. 41).</p>

            <h2 class="h5 mt-4">O que é guardado e quem vê</h2>
            <div class="table-responsive">
                <table class="table table-sm">
                    <thead><tr><th>Dado</th><th>Para quê</th><th>Quem vê</th></tr></thead>
                    <tbody>
                        <tr><td>Nome, e-mail e RA do aluno</td><td>Identificar o aluno nas matrículas, nas notas e no boletim</td><td>Administrador e professor</td></tr>
                        <tr><td>CPF do aluno (opcional)</td><td>Identificação oficial do aluno</td><td>Administrador, por inteiro; o professor vê só os dígitos do meio</td></tr>
                        <tr><td>Matrículas e notas</td><td>Calcular média e situação, emitir o boletim e manter o histórico escolar</td><td>Administrador e professor</td></tr>
                        <tr><td>Nome, e-mail e senha de quem usa o sistema</td><td>Entrar no sistema e controlar o que cada perfil pode fazer</td><td>Administrador; a senha ninguém vê, nem ele</td></tr>
                    </tbody>
                </table>
            </div>
            <p>O sistema não coleta dados sensíveis no sentido da lei (art. 5º, II), como saúde, religião ou origem racial, e não envia dados a terceiros.</p>

            <h2 class="h5 mt-4">Base legal</h2>
            <p>O tratamento se apoia no cumprimento de obrigação legal da escola e na execução do contrato de ensino (art. 7º, II e V). Por isso o cadastro não depende de consentimento. Se a escola atende menores de idade, o tratamento segue o melhor interesse do aluno (art. 14), e os pedidos são feitos pelo responsável legal.</p>

            <h2 class="h5 mt-4">Por quanto tempo</h2>
            <p>Enquanto o aluno tiver vínculo com a escola e, depois disso, pelo prazo em que a escola é obrigada a guardar o histórico escolar (art. 16, I). Quando o titular pede a eliminação, o sistema anonimiza o cadastro: nome, e-mail, RA e CPF são substituídos, e as notas ficam sem ligação com a pessoa.</p>

            <h2 class="h5 mt-4">Como os dados são protegidos</h2>
            <p>O CPF é gravado cifrado com AES-256-GCM e só o administrador o vê inteiro. Senhas ficam só como hash PBKDF2 com sal, e a conta é bloqueada depois de várias tentativas erradas. Cada perfil só acessa o que precisa, e a regra é conferida no servidor a cada pedido. Ver o CPF completo, cadastrar, editar, exportar, anonimizar e excluir um aluno ficam registrados numa auditoria com usuário, ação e horário.</p>

            <h2 class="h5 mt-4">Seus direitos</h2>
            <p>O aluno pode pedir à secretaria, a qualquer momento (art. 18):</p>
            <ul>
                <li>confirmar se a escola tem dados seus e receber uma cópia completa, num arquivo JSON que outro sistema consegue ler;</li>
                <li>corrigir dados errados ou desatualizados;</li>
                <li>anonimizar os dados pessoais quando deixarem de ser necessários;</li>
                <li>saber com quem os dados são compartilhados: com ninguém.</li>
            </ul>
        </div>
    |]
