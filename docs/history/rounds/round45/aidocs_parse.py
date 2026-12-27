import re,html
s=open('/root/rd-shmem-api.html',encoding='utf-8').read()
s=re.sub(r'<script.*?</script>|<style.*?</style>',' ',s,flags=re.S)
t=html.unescape(re.sub(r'<[^>]+>',' ',s))
t=re.sub(r'\s+',' ',t)
print(len(t))
for term in ['DATA_CMD_RD_SH_MEM_EP_DATA_BUFFER','struct data_cmd_rd_sh_mem_ep_data_buffer','Macros','Read Shared Memory Endpoint API']:
    i=t.find(term); print('TERM',term,i); print(t[max(0,i-1000):i+7000] if i>=0 else '')